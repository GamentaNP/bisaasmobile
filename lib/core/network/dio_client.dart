/// Single Dio singleton for the whole app.
/// Honors `docs/MOBILE_API_INTEGRATION_GUIDE.md:5` header + error contract.
library;

import 'dart:io' show HttpClient;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import '../config/api_config.dart';
import '../config/env.dart';
import '../security/tenant_store.dart';
import '../security/token_manager.dart';
import 'auth_interceptor.dart';
import 'certificate_pinning.dart';
import 'device_risk_interceptor.dart';
import 'install_identity_interceptor.dart';
import 'logging_interceptor.dart';
import '../connectivity/api_reachability.dart';
import 'refresh_interceptor.dart';
import 'request_coalescer.dart';
import 'request_id_interceptor.dart';
import 'response_cache_interceptor.dart';
import 'response_cache_store.dart';
import 'retry_interceptor.dart';
import 'tenant_interceptor.dart';

class DioClient {
  DioClient._(this.dio, this.reachability, this._cache);
  final Dio dio;

  /// Learns whether `/api/v1` is genuinely reachable from real request
  /// outcomes. Owned here because the interceptors that feed it are built in
  /// this class, and the offline banner reads it through the provider graph.
  final ApiReachability reachability;

  final ResponseCacheInterceptor? _cache;

  /// Empties the public-response cache, used on sign-out.
  ///
  /// Invalidates in-flight requests and drains writes before clearing, so a
  /// response from the previous session cannot repopulate the cache.
  Future<void> clearResponseCache() async {
    final cache = _cache;
    if (cache == null) return;
    await cache.clearStore();
  }

  static DioClient? _instance;

  static DioClient get instance => _instance!;
  static bool get isInitialized => _instance != null;

  static Future<DioClient> init({
    required TokenManager tokens,
    ResponseCacheStore? cache,
    TenantStore? tenants,
  }) async {
    if (_instance != null) return _instance!;
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        sendTimeout: ApiConfig.sendTimeout,
        headers: ApiConfig.defaultHeaders,
        // Let interceptors surface ApiException instead of DioException for non-2xx JSON
        validateStatus: (s) => s != null && s >= 200 && s < 300,
      ),
    );

    final reachability = ApiReachability();

    // Held so sign-out can drain and clear it; null when no cache is wired
    // (tests, and the web path where the database is not warmed at boot).
    ResponseCacheInterceptor? cacheInterceptor;
    if (cache != null) {
      // Deliberately a separate, interceptor-free client so a background
      // refresh cannot re-enter this one and recurse — but it must carry the
      // SAME TLS policy, or an unpinned revalidator could persist forged
      // bodies to the on-disk cache and defeat pinning on every later hit.
      final revalidator = Dio(
        BaseOptions(
          baseUrl: ApiConfig.baseUrl,
          connectTimeout: ApiConfig.connectTimeout,
          receiveTimeout: ApiConfig.receiveTimeout,
          sendTimeout: ApiConfig.sendTimeout,
          headers: ApiConfig.defaultHeaders,
          validateStatus: (s) => s != null && s >= 200 && s < 300,
        ),
      );
      _applyTlsPolicy(revalidator);
      // Background revalidation is still a network call: it must carry and log
      // a request id, or a stale-cache refresh is invisible in support logs.
      revalidator.interceptors.add(RequestIdInterceptor());
      revalidator.interceptors.add(AppLoggingInterceptor());
      // Stale-cache refreshes must honor Retry-After/429 backoff like any
      // other GET; this client has no auth-refresh recursion.
      revalidator.interceptors.add(RetryInterceptor(dio: revalidator));
      cacheInterceptor = ResponseCacheInterceptor(
        store: cache,
        reachability: reachability,
        revalidator: revalidator,
      );
    }

    dio.interceptors.addAll([
      RequestIdInterceptor(),
      InstallIdentityInterceptor(),
      DeviceRiskInterceptor(),
      // Sets `Authorization` (and X-Device-Name) before the next interceptor
      // runs, which is what lets the cache below key on the caller's credential
      // rather than treating every signed-in user as the same reader.
      AuthInterceptor(tokens, reachability),
      // The organization assertion, after the credential it asserts against.
      //
      // It must sit before the cache and the coalescer: both key on the
      // credential fingerprint *and* the X-Tenant assertion, so two
      // organizations reached with the same multi-membership token can never
      // share an entry. (Today only public data is cached, so this is defence
      // in depth, not a live leak.)
      TenantInterceptor(tenants ?? TenantStore.shared),
      // Serves a cached body first and revalidates behind the user.
      //
      // MUST sit after AuthInterceptor and before RequestCoalescer:
      //   * after auth, because the on-disk cache key is a hash of the bearer
      //     token — see RequestCoalescer.keyFor. Ahead of auth the header is
      //     absent, every signed-in request would hash as 'anon', and one
      //     account's user-scoped catalog would be served to the next.
      //   * before the coalescer, because a cache hit means there is no round
      //     trip left to deduplicate.
      // It may short-circuit with handler.resolve() from any position: Dio hands
      // each interceptor its own handler, so resolving a later one is normal.
      ?cacheInterceptor,
      RequestCoalescer(),
      // Dio invokes error interceptors in registration order. Auth maps the
      // error, tenant handling and coalescer cleanup run, then retry and refresh
      // may recover it.
      RetryInterceptor(dio: dio),
      RefreshInterceptor(tokens, dio),
      AppLoggingInterceptor(),
      if (kDebugMode)
        // Never print headers or bodies: they carry the bearer PAT, BYOK
        // secrets, passwords and one-time id_tokens.
        PrettyDioLogger(
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          compact: true,
        ),
    ]);

    _applyTlsPolicy(dio);

    _instance = DioClient._(dio, reachability, cacheInterceptor);
    return _instance!;
  }

  /// TLS policy — native only (web uses browser trust). Applied to every
  /// client this class creates, including the cache revalidator.
  static void _applyTlsPolicy(Dio client) {
    if (kIsWeb) return;
    final adapter = client.httpClientAdapter as IOHttpClientAdapter;
    // Debug mode is required as well as the dev flavor: a release build that
    // forgets `--dart-define=ENV=prod` must never relax certificate checks.
    if (kDebugMode && currentEnv().isDev) {
      // Laragon dev cert is self-signed → allow for the dev hosts only.
      // Physical device needs LAN IP (192.168.x.x) via adb reverse / Wi-Fi.
      final allowedHosts = _devCertificateHosts();
      adapter.createHttpClient = () {
        final c = HttpClient();
        c.badCertificateCallback = (cert, host, port) =>
            _isDevHost(host, allowedHosts);
        return c;
      };
    } else {
      // Prod/staging: pin when pins are configured; no pins → standard validation.
      CertificatePinning.apply(
        adapter,
        host: Uri.parse(ApiConfig.baseUrl).host,
      );
    }
  }

  /// Hosts whose self-signed certificates are tolerated in debug dev builds.
  /// Includes the configured base URL host so an `API_HOST` override still works.
  static Set<String> _devCertificateHosts() =>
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
  static bool _isDevHost(String host, Set<String> allowed) {
    if (allowed.contains(host)) return true;

    return host.startsWith('192.168.') ||
        host.startsWith('10.0.') ||
        host.startsWith('172.16.');
  }

  /// Update Accept-Language without recreating Dio.
  void setLocale(String locale) {
    dio.options.headers['Accept-Language'] = locale;
  }
}
