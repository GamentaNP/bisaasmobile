library;

/// Typed failure plumbing for data sources.
///
/// Contract (AGENTS.md → "Every network call honors `X-Request-Id` logging,
/// `X-RateLimit-*` backoff, and `Retry-After` on 429"):
///
/// A data source MUST NOT collapse a transport failure, a 5xx or a contract
/// drift into an "empty" list. Doing so turns "the server is down" and "you
/// have no rows" into the same pixels, and the user has no way to tell a real
/// empty state from a broken one.
///
/// The rules this file enforces:
///
///  * A failed request throws [ApiException]. The presentation layer catches it
///    and renders an error + retry affordance.
///  * A *successful* request whose body cannot be parsed is a contract drift,
///    and it throws too — never "0 results".
///  * A successful request that genuinely carries zero rows is the only thing
///    that may produce an empty collection.
///
/// [ApiException] already carries the server's frozen `error.code`, the
/// display-safe message, validation `details`, and the `X-Request-Id` needed
/// for a support report.
import 'package:dio/dio.dart';

import '../localization/l10n.dart';
import 'api_exception.dart';

/// Converts a caught error into the canonical [ApiException].
///
/// The server's error contract is `{error: {code, message, details}}` —
/// per-field validation errors live at `error.details` only; there is no
/// top-level `errors` mirror (`MOBILE_API_INTEGRATION_GUIDE.md:86-89`).
/// When the body is not JSON at all (a proxy HTML error page, an empty 502)
/// the status code still carries the truth, so the status-derived code is
/// used instead of inventing one.
///
/// A [DioException] becomes the server's own error; an [ApiException] passes
/// through unchanged; anything else (a parse failure, a bug) becomes a
/// generic one that still carries the original message.
ApiException toApiException(Object error) {
  if (error is ApiException) return error;

  if (error is DioException) {
    // AuthInterceptor already built the canonical ApiException, including the
    // server's `x-request-id`. Do not rebuild it from the request header: that
    // discards the correlation id support and Crashlytics need.
    final wrapped = error.error;
    if (wrapped is ApiException) return wrapped;

    final status = error.response?.statusCode ?? 0;
    final body = error.response?.data;
    final serverRequestId =
        error.response?.headers.value('x-request-id') ??
        _bodyRequestId(body) ??
        error.requestOptions.headers['X-Request-Id'] as String?;

    if (body is Map<String, dynamic>) {
      return ApiException.fromJson(
        status == 0 ? 500 : status,
        body,
        requestId: serverRequestId,
      );
    }

    // No JSON body. Keep the status code honest; a transport failure (no
    // response at all) is a service-unavailable condition.
    if (status == 0) {
      return ApiException(
        statusCode: 0,
        code: ApiErrorCode.serviceUnavailable,
        message: _transportMessage(error),
        requestId: serverRequestId,
      );
    }

    return ApiException(
      statusCode: status,
      code: apiErrorCodeForStatus(status),
      message: _statusMessage(status),
      requestId: serverRequestId,
    );
  }

  return ApiException(
    statusCode: 0,
    code: ApiErrorCode.unknown,
    message: error.toString(),
  );
}

String? _bodyRequestId(Object? body) {
  if (body is! Map) return null;
  final top = body['request_id'];
  if (top is String && top.isNotEmpty) return top;
  final error = body['error'];
  if (error is Map) {
    final nested = error['request_id'];
    if (nested is String && nested.isNotEmpty) return nested;
  }
  return null;
}

/// Maps an HTTP status to the closest frozen error code.
///
/// Only used when the server did not send a JSON error body — a JSON body
/// always wins because its `error.code` is the contract.
ApiErrorCode apiErrorCodeForStatus(int status) {
  if (status == 401) return ApiErrorCode.authUnauthenticated;
  if (status == 403) return ApiErrorCode.forbidden;
  if (status == 404) return ApiErrorCode.notFound;
  if (status == 422) return ApiErrorCode.validationError;
  if (status == 426) return ApiErrorCode.upgradeRequired;
  if (status == 429) return ApiErrorCode.rateLimitExceeded;
  if (status >= 500) return ApiErrorCode.serviceUnavailable;
  return ApiErrorCode.unknown;
}

/// The status copy lives next to the exception (`localizedStatusMessage`) so
/// the JSON-body-without-message path and this path cannot drift apart.
String _statusMessage(int status) => localizedStatusMessage(status);

String _transportMessage(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return appL10n().errTimeout;
    case DioExceptionType.connectionError:
      return appL10n().errUnreachable;
    case DioExceptionType.cancel:
      return appL10n().errCancelled;
    case DioExceptionType.badCertificate:
      return appL10n().errBadCertificate;
    case DioExceptionType.badResponse:
    case DioExceptionType.unknown:
      return e.message ?? appL10n().errRequestFailed;
    // `transformTimeout` was added in Dio 5.7 and is not a transport failure
    // the user can act on beyond retrying.
    case DioExceptionType.transformTimeout:
      return appL10n().errTransformTimeout;
  }
}

/// Raised when a 2xx response body does not match the documented contract.
///
/// This is *not* an [ApiException]: the server answered, so there is no HTTP
/// status to report. It is a distinct type precisely so the UI can say
/// "the server sent something we don't understand" instead of pretending the
/// user has no data.
class ContractViolation implements Exception {
  const ContractViolation(this.message, {this.endpoint});

  final String message;
  final String? endpoint;

  @override
  String toString() => 'ContractViolation(${endpoint ?? '?'}): $message';
}
