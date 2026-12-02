/// Secure token lifecycle per `MOBILE_API_INTEGRATION_GUIDE.md:2.2` + `env.dart`.
/// Bearer token + expires_at stored in Keychain/Keystore via flutter_secure_storage.
/// Device name is stable per install; used as X-Device-Name on refresh.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Notifies listeners whenever the session presence may have changed
/// ([persist] / [clear]). The go_router instance listens to this
/// (`refreshListenable`) so the auth guard re-runs at the moment a token
/// appears or disappears — logout and a failed mid-session refresh otherwise
/// leave the user on a protected screen until the next navigation.
class TokenManager extends ChangeNotifier {
  TokenManager({FlutterSecureStorage? storage})
    : _s = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _s;

  /// In-memory mirror of the bearer token. Every request reads it; a platform
  /// channel round trip per request adds latency and main-isolate jank on
  /// low-end devices. Kept in lockstep by [persist] and [clear] (including
  /// refresh rotation, which calls [persist]).
  String? _cachedToken;
  int _sessionRevision = 0;
  Future<void> _mutations = Future<void>.value();

  int get sessionRevision => _sessionRevision;

  /// The app-wide instance — lazily created on first access, reused by the
  /// auth feature, router and interceptor chain so there is exactly one
  /// TokenManager per process (single storage, single device name).
  static final TokenManager shared = TokenManager();

  static const _kToken = 'auth_token';
  static const _kExpiresAt = 'auth_expires_at'; // ISO-8601 or empty
  static const _kDeviceName = 'device_name';

  /// Stable, platform-aware device name — generated once per install and
  /// reused for `X-Device-Name` on token refresh.
  static Future<String> resolveDeviceName(TokenManager tokens) async {
    final existing = await tokens.readDeviceName();
    if (existing != null && existing.isNotEmpty) return existing;
    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      _ => 'web',
    };
    final name = '$platform-${DateTime.now().millisecondsSinceEpoch}';
    await tokens.setDeviceName(name);
    return name;
  }

  Future<String?> readToken() async {
    final revision = _sessionRevision;
    await _mutations;
    if (revision != _sessionRevision) return readToken();
    if (_cachedToken != null) return _cachedToken;
    final stored = await _s.read(key: _kToken);
    if (revision != _sessionRevision) return readToken();
    if (stored != null && stored.isNotEmpty) _cachedToken = stored;
    return stored;
  }

  Future<String?> readExpiresAt() => _s.read(key: _kExpiresAt);
  Future<String?> readDeviceName() => _s.read(key: _kDeviceName);

  /// Persists a new session, serialized with other token mutations.
  Future<void> persist({
    required String token,
    String? expiresAt,
    String? deviceName,
  }) {
    final revision = ++_sessionRevision;
    return _serialize(() async {
      await _writeSession(token, expiresAt, deviceName);
      if (revision == _sessionRevision) {
        _cachedToken = token;
        notifyListeners();
      }
    });
  }

  /// Persists a rotated token only while the original session is still current.
  Future<bool> persistRotatedIfCurrent({
    required int revision,
    required String token,
    String? expiresAt,
    String? deviceName,
  }) {
    return _serialize(() async {
      if (revision != _sessionRevision) return false;
      await _writeSession(token, expiresAt, deviceName);
      if (revision != _sessionRevision) return false;
      _sessionRevision++;
      _cachedToken = token;
      notifyListeners();
      return true;
    });
  }

  Future<bool> clearIfCurrent(int revision) async {
    if (revision != _sessionRevision) return false;
    await clear();
    return true;
  }

  Future<void> _writeSession(
    String token,
    String? expiresAt,
    String? deviceName,
  ) async {
    // Write metadata first and the token LAST: the token is the commit marker,
    // so a crash mid-write leaves either no session or a session whose expiry
    // and device name are already present — never a token with stale metadata.
    if (expiresAt != null) {
      await _s.write(key: _kExpiresAt, value: expiresAt);
    } else {
      await _s.delete(key: _kExpiresAt);
    }
    if (deviceName != null) {
      await _s.write(key: _kDeviceName, value: deviceName);
    } else {
      await _s.delete(key: _kDeviceName);
    }
    await _s.write(key: _kToken, value: token);
  }

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final result = _mutations.then((_) => operation());
    _mutations = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return result;
  }

  Future<void> setDeviceName(String name) =>
      _s.write(key: _kDeviceName, value: name);

  Future<void> clear() {
    final revision = ++_sessionRevision;
    _cachedToken = null;
    return _serialize(() async {
      await _s.delete(key: _kToken);
      await _s.delete(key: _kExpiresAt);
      if (revision == _sessionRevision) notifyListeners();
    });
  }

  /// True when `expires_at` is < 7 days away (or missing and caller wants proactive check).
  Future<bool> shouldRefresh() async {
    final raw = await readExpiresAt();
    if (raw == null || raw.isEmpty) return false; // server says no expiry
    final dt = DateTime.tryParse(raw);
    if (dt == null) return false;
    return dt.difference(DateTime.now()).inDays < 7;
  }
}
