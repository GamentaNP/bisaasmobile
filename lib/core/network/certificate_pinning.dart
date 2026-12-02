/// Certificate pinning for prod/staging (security plan W2.4).
///
/// Compares SHA-256 of the leaf certificate DER against configured pins.
/// Pins are injected at compile time via `--dart-define` so they never appear
/// in committed code:
///
///   flutter build appbundle \
///     --dart-define=CERT_PIN_1=sha256/AAAA... \
///     --dart-define=CERT_PIN_2=sha256/BBBB...  # (backup pin — rotate safely)
///
/// Compute a pin:
///   openssl s_client -connect lovemcq.com:443 </dev/null \
///     | openssl x509 -outform DER \
///     | openssl dgst -sha256 -binary \
///     | openssl base64
/// Then prefix with `sha256/`.
///
/// HOSTING NOTE (lovemcq.com): production sits behind Cloudflare, which
/// serves a Let's Encrypt `YE1` edge certificate valid for roughly 90 days
/// and rotates it automatically (current leaf: 2026-11-14 -> 2027-02-12).
/// Two consequences:
///   - The two slots currently carry the SAME live leaf pin. There is no
///     future certificate to pre-pin, so the backup slot is a rotation
///     placeholder until a stable-key certificate exists.
///   - Re-pin on every renewal (or before Feb 2027) or the release will
///     stop trusting the edge. For a Play Store build, prefer a Cloudflare
///     custom certificate with a key you control, or drop leaf pinning for
///     the zone deliberately - never ship a stale pin.
///
/// Fail-safe by construction:
/// - When pins are configured, any certificate that does not match is rejected
///   (fail-closed).
/// - When pins are empty (dev / no dart-define), standard chain validation
///   applies — no pinning bypass, just no extra pinning.
/// - Laragon dev (`bisaas.test` / `10.0.2.2`) always bypasses pinning and
///   uses the permissive `badCertificateCallback` set in DioClient.
///
/// ROTATION RUNBOOK (W2.4) — do this BEFORE the leaf cert expires:
///
///   1. Request the RENEWAL certificate from the same CA as soon as it is
///      issued (do not wait for the current one to expire).
///   2. Compute its pin with the command above; put it in the FIRST free
///      CERT_PIN_n slot of `dart_defines/production.json` (the class holds up
///      to three). Two live pins at once is the whole point — an app that
///      trusts both the current and the next key cannot be bricked by
///      renewal, and the fleet keeps working across release lag.
///   3. Ship a normal release with both pins.
///   4. Only after the new release covers the fleet (watch X-Device-Risk /
///      support volume; allow one full release cycle), the OLD pin may be
///      dropped from the config. Never drop before coverage.
///
/// KNOWN LIMITATION, deliberately accepted for now: these are LEAF pins. A
/// leaf pin breaks whenever the CA re-issues on a different key, even mid-
/// term (CA key compromise response, some automated renewals). The stronger
/// practice is SPKI pinning of the INTERMEDIATE CA:
///
///   openssl s_client -connect lovemcq.com:443 -showcerts </dev/null \
///     | openssl x509 -in /dev/stdin -outform DER ...   # 2nd cert in chain
///     | openssl dgst -sha256 -binary | openssl base64
///
/// Migrating to intermediate/SPKI pins means changing `pinFor` to hash each
/// chain certificate rather than only the leaf — same fail-closed shape,
/// one code change. Schedule it with the next pin rotation, not on its own.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;

import '../config/env.dart';

abstract final class CertificatePinning {
  // ---------------------------------------------------------------------------
  // Compile-time injection — populate via --dart-define in CI/CD.
  // Up to 3 pins supported (primary + 2 backup/rotation slots).
  // ---------------------------------------------------------------------------
  static const _pin1 = String.fromEnvironment('CERT_PIN_1', defaultValue: '');
  static const _pin2 = String.fromEnvironment('CERT_PIN_2', defaultValue: '');
  static const _pin3 = String.fromEnvironment('CERT_PIN_3', defaultValue: '');

  /// Resolved list of non-empty pins for the current build.
  static List<String> get prodPins => [
    if (_pin1.isNotEmpty) _pin1,
    if (_pin2.isNotEmpty) _pin2,
    if (_pin3.isNotEmpty) _pin3,
  ];

  /// Whether this build has at least one usable pin.
  ///
  /// A pin that is still the `__REPLACE_…__` placeholder is **not** usable:
  /// treating it as configured would let a release ship with pinning that
  /// can never match a real certificate.
  static bool get pinsConfigured {
    final pins = prodPins;
    if (pins.isEmpty) return false;
    return pins.every((p) => !_isPlaceholder(p));
  }

  /// Whether a pin value is a deployment placeholder rather than a real pin.
  static bool _isPlaceholder(String pin) {
    final upper = pin.toUpperCase();
    return upper.contains('REPLACE') ||
        upper.contains('PLACEHOLDER') ||
        upper.contains('TODO') ||
        upper.contains('XXXX');
  }

  /// The hosts this build must never relax TLS for.
  ///
  /// The dev certificate shim (`DioClient`) allows a self-signed certificate
  /// for the configured base URL's host. That is right for `bisaas.test` and
  /// wrong for `lovemcq.com`: a debug build pointed at production must not
  /// accept a forged certificate for it.
  static const productionHosts = <String>{
    'lovemcq.com',
    'www.lovemcq.com',
    'staging.lovemcq.com',
  };

  /// Applies pinning to [adapter] for [host].
  ///
  /// - Dev hosts (`bisaas.test`, `10.0.2.2`) → no-op (DioClient already
  ///   uses `badCertificateCallback` for those).
  /// - No pins configured in a **production** build → **throws**. A release
  ///   that ships without pinning is silently weaker than the one that was
  ///   reviewed, so the app refuses to talk to the API at all rather than
  ///   quietly degrading. Staging keeps standard chain validation, because a
  ///   staging box is not the thing being defended.
  /// - Pins configured → fail-closed: reject any cert not in [prodPins].
  static void apply(
    IOHttpClientAdapter adapter, {
    required String host,
    List<String>? pins,
  }) {
    if (_isDevHost(host)) return;

    final effective = pins ?? prodPins;
    final usable = effective.where((p) => !_isPlaceholder(p)).toList();

    if (usable.isEmpty) {
      // A release is the artefact users run. Keying this on `ENV=prod` alone
      // let a release built with the default dev flavor (and pointed at a
      // production host via API_HOST) ship unpinned. Refuse both a production
      // flavor and any release build.
      if (currentEnv().isProd || kReleaseMode) {
        throw StateError(
          'Certificate pinning is not configured for this release build. '
          'Pass the pins via --dart-define-from-file=dart_defines/production.json '
          '(CERT_PIN_1 at minimum). Refusing to start: an unpinned release is '
          'not the artefact that was reviewed.',
        );
      }
      return; // debug/staging with no pins: standard validation only
    }

    adapter.validateCertificate = (cert, h, port) {
      final pin = pinFor(cert);
      // Unknown/uncomputable cert → reject. Fail closed.
      return pin != null && usable.contains(pin);
    };
  }

  /// Whether [host] is one of the local development hosts.
  ///
  /// Exact match: `bisaas.test.evil.com` must not inherit the dev no-op.
  static bool _isDevHost(String host) =>
      host == 'bisaas.test' || host == '10.0.2.2';

  /// Returns `sha256/<base64 digest>` of the leaf certificate DER, or null.
  static String? pinFor(X509Certificate? cert) {
    if (cert == null) return null;
    try {
      return 'sha256/${base64.encode(sha256.convert(cert.der).bytes)}';
    } on Object {
      return null;
    }
  }
}
