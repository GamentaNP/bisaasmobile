/// Native TLS policy: pinning for production hosts and the Laragon dev shim.
///
/// Kept behind a conditional import so the web build never resolves `dart:io`
/// or `dio/io.dart`.
library;

import 'dart:io' show HttpClient;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

import '../config/api_config.dart';
import '../config/env.dart';
import 'certificate_pinning.dart';

/// Applies the TLS policy to [client]. No-op on web (caller uses the stub).
void applyTlsPolicy(Dio client) {
  final adapter = client.httpClientAdapter as IOHttpClientAdapter;
  // Debug mode is required as well as the dev flavor: a release build that
  // forgets `--dart-define=ENV=prod` must never relax certificate checks.
  if (kDebugMode && currentEnv().isDev) {
    // Laragon dev cert is self-signed -> allow for the dev hosts only.
    final allowedHosts = _devCertificateHosts();
    adapter.createHttpClient = () {
      final c = HttpClient();
      c.badCertificateCallback = (cert, host, port) =>
          _isDevHost(host, allowedHosts);
      return c;
    };
  } else {
    // Prod/staging: pin when pins are configured; no pins -> standard validation.
    CertificatePinning.apply(
      adapter,
      host: Uri.parse(ApiConfig.baseUrl).host,
    );
  }
}

/// Hosts whose self-signed certificates are tolerated in debug dev builds.
/// Includes the configured base URL host so an `API_HOST` override still works.
Set<String> _devCertificateHosts() =>
    {
        'bisaas.test',
        '10.0.2.2',
        'localhost',
        '127.0.0.1',
        Uri.parse(ApiConfig.baseUrl).host,
      }
      // A production host is never a development host, even when a debug
      // build is pointed at it with `--dart-define=API_HOST=…`. Accepting a
      // self-signed certificate for `lovemcq.com` would hand anyone who can
      // intercept the connection a working MITM against the live API.
      ..removeWhere((h) => CertificatePinning.productionHosts.contains(h))
      ..removeWhere((h) => h.isEmpty);

/// Private LAN addresses are allowed so a physical device on Wi-Fi can reach
/// the Laragon host; everything else is rejected even in debug.
bool _isDevHost(String host, Set<String> allowed) {
  if (allowed.contains(host)) return true;

  return host.startsWith('192.168.') ||
      host.startsWith('10.0.') ||
      host.startsWith('172.16.');
}
