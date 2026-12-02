/// Bearer + refresh interceptor.
/// Contracts: `MOBILE_API_INTEGRATION_GUIDE.md:2.2`.
library;

import 'package:dio/dio.dart';

import '../localization/l10n.dart';
import '../connectivity/api_reachability.dart';
import '../logging/app_logger.dart';
import '../security/token_manager.dart';
import 'api_exception.dart';
import 'api_failure.dart';
import 'app_update_gate.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._tokens, [this._reachability]);
  static const sessionRevisionKey = 'authSessionRevision';
  final TokenManager _tokens;

  /// Optional: when supplied, every outcome feeds the reachability tracker that
  /// drives the offline banner. Null in tests and anywhere Dio is built without
  /// the full app graph.
  final ApiReachability? _reachability;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final expectedRevision =
          options.extra[sessionRevisionKey] ?? _tokens.sessionRevision;
      if (expectedRevision is! int ||
          expectedRevision != _tokens.sessionRevision) {
        throw StateError('Session changed before request replay');
      }
      options.extra[sessionRevisionKey] = expectedRevision;
      final token = await _tokens.readToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      } else {
        // A replayed RequestOptions can carry the previous session's header;
        // never send it without a live token.
        options.headers.remove('Authorization');
      }
      // Always honor Accept + optional device header for refresh rotation
      options.headers.putIfAbsent('Accept', () => 'application/json');
      final deviceName = await _tokens.readDeviceName();
      if (deviceName != null) options.headers['X-Device-Name'] = deviceName;
      if (expectedRevision != _tokens.sessionRevision) {
        throw StateError('Session changed before request replay');
      }
    } catch (e, st) {
      // A `void async` interceptor that throws never settles its handler: Dio
      // has no timeout for that and the request hangs forever. Reject instead.
      AppLogger.w('auth interceptor failed: $e', e, st);
      handler.reject(
        DioException(requestOptions: options, error: e),
      );
      return;
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    // Note the ordering: reachability is recorded from the transport outcome,
    // before any mapping, so a 500 still counts as "the API answered".
    _reachability?.observeError(err);
    final reqId =
        err.response?.headers.value('x-request-id') ??
        err.requestOptions.headers['X-Request-Id'] as String?;

    // Map any JSON error body to ApiException
    final data = err.response?.data;
    if (data is Map<String, dynamic> && err.response != null) {
      final status = err.response!.statusCode ?? 0;
      // Don't throw for pass-through 401 — let caller decide refresh-vs-logout
      final apiEx = ApiException.fromJson(status, data, requestId: reqId);
      // A 426 refuses this *build*, not this request, so latch it globally
      // before the error propagates — no screen of this build can work.
      AppUpdateGate.instance.observe(apiEx);
      return handler.next(
        DioException(
          requestOptions: err.requestOptions,
          response: err.response,
          type: err.type,
          error: apiEx,
        ),
      );
    }

    // Non-JSON (HTML fallback when Accept header missing upstream) — surface generic
    if (err.response?.statusCode != null) {
      final status = err.response!.statusCode!;
      final apiEx = ApiException(
        statusCode: status,
        code: apiErrorCodeForStatus(status),
        message: err.message ?? appL10n().errRequestFailed,
        requestId: reqId,
      );
      return handler.next(
        DioException(
          requestOptions: err.requestOptions,
          response: err.response,
          type: err.type,
          error: apiEx,
        ),
      );
    }

    handler.next(err);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    // Any response — including 4xx and 5xx — proves the API is reachable.
    _reachability?.observeResponse(response);
    handler.next(response);
  }
}
