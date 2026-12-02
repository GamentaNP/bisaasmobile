import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../analytics/crash_reporting.dart';
import '../logging/app_logger.dart';

/// Structured network logging with `X-Request-Id` and `X-RateLimit-*`.
/// In release, only errors are logged to avoid PII leakage.
class AppLoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      final id = options.headers['X-Request-Id'];
      AppLogger.d('--> ${options.method} ${options.uri} id=$id');
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (kDebugMode) {
      final id =
          response.headers.value('x-request-id') ??
          response.requestOptions.headers['X-Request-Id'];
      final limit = response.headers.value('x-ratelimit-remaining');
      AppLogger.d(
        '<-- ${response.statusCode} ${response.requestOptions.uri} id=$id '
        'remaining=$limit',
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final id =
        err.response?.headers.value('x-request-id') ??
        err.requestOptions.headers['X-Request-Id'];
    if (kDebugMode) {
      AppLogger.w(
        '<-- ERR ${err.response?.statusCode} ${err.requestOptions.uri} '
        'id=$id msg=${err.message}',
      );
    } else {
      // In release only status + request id: URIs carry user-controlled
      // query values (search terms, ids) and exception text can carry PII.
      // The device-token path is an install credential, not an id: redact it
      // even though it is a path rather than a query value.
      final path = err.requestOptions.uri
          .replace(query: '')
          .toString()
          .replaceAll(
            RegExp('/device-tokens/[^/]+'),
            '/device-tokens/<redacted>',
          );
      AppLogger.w('<-- ERR ${err.response?.statusCode} $path id=$id');
      // One bounded, structured breadcrumb per failed request: enough to see
      // 429/backoff impact without logging paths with user query values.
      unawaited(
        CrashReporting.log(
          'api_error:${err.response?.statusCode ?? 0}:${err.requestOptions.method}',
        ),
      );
    }
    handler.next(err);
  }
}
