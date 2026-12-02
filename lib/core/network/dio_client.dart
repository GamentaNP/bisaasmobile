/// Single Dio singleton for the whole app.
/// Honors `docs/MOBILE_API_INTEGRATION_GUIDE.md:5` header + error contract.
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import '../config/api_config.dart';
import '../security/tenant_store.dart';
import '../security/token_manager.dart';
import 'auth_interceptor.dart';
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
import 'tls_policy_stub.dart'
    if (dart.library.io) 'tls_policy_io.dart';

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
      applyTlsPolicy(revalidator);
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

    applyTlsPolicy(dio);

    _instance = DioClient._(dio, reachability, cacheInterceptor);
    return _instance!;
  }

  /// Update Accept-Language without recreating Dio.
  void setLocale(String locale) {
    dio.options.headers['Accept-Language'] = locale;
  }
}
