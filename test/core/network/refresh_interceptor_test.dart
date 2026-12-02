import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:bisaasmobile/core/network/auth_interceptor.dart';
import 'package:bisaasmobile/core/network/refresh_interceptor.dart';
import 'package:bisaasmobile/core/network/request_coalescer.dart';
import 'package:bisaasmobile/core/network/retry_interceptor.dart';
import 'package:bisaasmobile/core/security/token_manager.dart';

class MockSecureStorage extends Mock implements FlutterSecureStorage {}

ResponseBody _json(Object body, int code) => ResponseBody.fromString(
  jsonEncode(body),
  code,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

class ScriptedAdapter implements HttpClientAdapter {
  ScriptedAdapter(this.responses);
  final List<Object> responses;
  final List<RequestOptions> requests = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final entry = responses[requests.length - 1];
    if (entry is DioException) throw entry;
    return entry as ResponseBody;
  }
}

const _okProtected = '{"success":true,"data":{"attemptId":7}}';

/// Order-independent adapter for concurrent-401 tests: it answers by path
/// rather than by request index, because two GETs race to the transport.
class BurstAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  int refreshes = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == '/auth/refresh') {
      refreshes++;
      return _json(
        {
          'success': true,
          'data': {
            'token': 'fresh-token',
            'expires_at': '2027-01-01T00:00:00Z',
          },
        },
        200,
      );
    }
    if (options.extra['skipAuthRefresh'] == true) {
      return ResponseBody.fromString(
        _okProtected,
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return _json({'message': 'expired'}, 401);
  }
}

class LateBurstAdapter implements HttpClientAdapter {
  final firstReplayStarted = Completer<void>();
  final firstReplayRelease = Completer<void>();
  final secondReplayStarted = Completer<void>();
  final secondReplayRelease = Completer<void>();
  final secondOriginal = Completer<void>();
  final thirdOriginal = Completer<void>();
  int refreshes = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path == '/auth/refresh') {
      refreshes++;
      return _json({
        'data': {'token': 'fresh-token'},
      }, 200);
    }
    if (options.extra['skipAuthRefresh'] == true) {
      if (options.path == '/first') {
        firstReplayStarted.complete();
        await firstReplayRelease.future;
      } else if (options.path == '/second') {
        secondReplayStarted.complete();
        await secondReplayRelease.future;
      }
      return _json({'success': true, 'data': {}}, 200);
    }
    if (options.path == '/second') secondOriginal.complete();
    if (options.path == '/third') thirdOriginal.complete();
    return _json({'message': 'expired'}, 401);
  }
}

class GatedRefreshAdapter implements HttpClientAdapter {
  GatedRefreshAdapter({this.refreshStatus = 200});

  final int refreshStatus;
  final refreshStarted = Completer<void>();
  final releaseRefresh = Completer<void>();
  final requests = <RequestOptions>[];
  bool refreshFinished = false;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == '/auth/refresh') {
      refreshStarted.complete();
      await releaseRefresh.future;
      refreshFinished = true;
      return _json(
        refreshStatus == 200
            ? {
                'data': {'token': 'rotated-token'},
              }
            : {'message': 'refresh refused'},
        refreshStatus,
      );
    }
    if (options.extra['skipAuthRefresh'] == true) {
      return _json({'success': true, 'data': {}}, 200);
    }
    return _json({'message': 'expired'}, 401);
  }
}

class GatedUnauthorizedAdapter implements HttpClientAdapter {
  final requestStarted = Completer<void>();
  final releaseRequest = Completer<void>();
  final requests = <RequestOptions>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == '/protected') {
      requestStarted.complete();
      await releaseRequest.future;
    }
    return _json({'message': 'expired'}, 401);
  }
}

class RetryAfterSwitchAdapter implements HttpClientAdapter {
  final firstStarted = Completer<void>();
  final requests = <RequestOptions>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (requests.length == 1) {
      firstStarted.complete();
      return _json({'message': 'unavailable'}, 503);
    }
    return _json({'success': true, 'data': {}}, 200);
  }
}

void main() {
  late MockSecureStorage storage;
  late TokenManager tokens;

  setUp(() {
    storage = MockSecureStorage();
    when(() => storage.read(key: any(named: 'key'))).thenAnswer((inv) async {
      final key = inv.namedArguments[#key] as String;
      return switch (key) {
        'auth_token' => 'expired-token',
        'device_name' => 'dev-1',
        _ => null,
      };
    });
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((_) async {});
    when(() => storage.delete(key: any(named: 'key'))).thenAnswer((_) async {});
    tokens = TokenManager(storage: storage);
  });

  Dio buildDio(ScriptedAdapter adapter) {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://api.example.com',
        headers: {'Authorization': 'Bearer expired-token'},
      ),
    )..httpClientAdapter = adapter;
    dio.interceptors.add(RefreshInterceptor(tokens, dio));
    return dio;
  }

  test(
    '401 → refresh → original request replayed with the new token',
    () async {
      final adapter = ScriptedAdapter([
        _json({'message': 'expired'}, 401),
        _json(
          {
            'success': true,
            'data': {
              'token': 'fresh-token',
              'expires_at': '2027-01-01T00:00:00Z',
            },
          },
          200,
        ),
        ResponseBody.fromString(
          _okProtected,
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      ]);
      final dio = buildDio(adapter);

      final res = await dio.get<dynamic>('/quiz/attempts/7');
      expect(res.statusCode, 200);

      // Request 2 is the single-use rotation with the device header.
      expect(adapter.requests[1].path, '/auth/refresh');
      expect(adapter.requests[1].headers['X-Device-Name'], 'dev-1');
      // Request 3 is the replay carrying the rotated token — and can never
      // trigger a second refresh (skipAuthRefresh extra).
      expect(
        adapter.requests[2].headers['Authorization'],
        'Bearer fresh-token',
      );
      expect(adapter.requests[2].extra['skipAuthRefresh'], isTrue);
      verify(() => storage.write(key: 'auth_token', value: 'fresh-token'))
          .called(1);
      // The rotation's expiry must be persisted too, or `shouldRefresh()` stays
      // true and every cold start rotates the single-use token again.
      verify(
        () => storage.write(
          key: 'auth_expires_at',
          value: '2027-01-01T00:00:00Z',
        ),
      ).called(1);
    },
  );

  test('production interceptor order refreshes a JSON 401', () async {
    final adapter = ScriptedAdapter([
      _json({'message': 'expired'}, 401),
      _json({
        'success': true,
        'data': {'token': 'fresh-token'},
      }, 200),
      _json({
        'success': true,
        'data': {'attemptId': 7},
      }, 200),
    ]);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      ..httpClientAdapter = adapter;
    dio.interceptors.addAll([
      AuthInterceptor(tokens),
      RequestCoalescer(),
      RetryInterceptor(dio: dio),
      RefreshInterceptor(tokens, dio),
    ]);

    final response = await dio.get<dynamic>('/quiz/attempts/7');

    expect(response.statusCode, 200);
    expect(adapter.requests.map((request) => request.path), [
      '/quiz/attempts/7',
      '/auth/refresh',
      '/quiz/attempts/7',
    ]);
  });

  test('a JSON failure does not strand subsequent identical GETs', () async {
    final adapter = ScriptedAdapter([
      _json({'message': 'unavailable'}, 503),
      _json({'success': true, 'data': {}}, 200),
    ]);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      ..httpClientAdapter = adapter;
    final coalescer = RequestCoalescer();
    dio.interceptors.addAll([
      AuthInterceptor(tokens),
      coalescer,
      RetryInterceptor(dio: dio, maxRetries: 0),
      RefreshInterceptor(tokens, dio),
    ]);

    await expectLater(dio.get<dynamic>('/test'), throwsA(isA<DioException>()));
    expect(coalescer.inFlightCount, 0);
    expect(
      (await dio.get<dynamic>('/test').timeout(const Duration(seconds: 1)))
          .statusCode,
      200,
    );
  });

  test(
    'production interceptor order retries a retryable JSON response',
    () async {
      final adapter = ScriptedAdapter([
        _json({'message': 'unavailable'}, 503),
        _json({'success': true, 'data': {}}, 200),
      ]);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = adapter;
      dio.interceptors.addAll([
        AuthInterceptor(tokens),
        RequestCoalescer(),
        RetryInterceptor(dio: dio, maxRetries: 1, baseDelay: Duration.zero),
        RefreshInterceptor(tokens, dio),
      ]);

      final response = await dio.get<dynamic>('/test');
      expect(response.statusCode, 200);
      expect(adapter.requests, hasLength(2));
    },
  );

  test('an anonymous 401 does not attempt refresh', () async {
    when(() => storage.read(key: 'auth_token')).thenAnswer((_) async => null);
    final adapter = ScriptedAdapter([
      _json({'message': 'sign in'}, 401),
    ]);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      ..httpClientAdapter = adapter;
    dio.interceptors.addAll([
      AuthInterceptor(tokens),
      RefreshInterceptor(tokens, dio),
    ]);

    await expectLater(dio.get<dynamic>('/test'), throwsA(isA<DioException>()));
    expect(adapter.requests.map((request) => request.path), ['/test']);
    verifyNever(() => storage.delete(key: 'auth_token'));
  });

  test(
    'a rejected social sign-in does not refresh an existing session',
    () async {
      final adapter = ScriptedAdapter([
        _json({'message': 'invalid'}, 401),
      ]);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = adapter;
      dio.interceptors.addAll([
        AuthInterceptor(tokens),
        RefreshInterceptor(tokens, dio),
      ]);

      await expectLater(
        dio.post<dynamic>('/auth/social/google'),
        throwsA(isA<DioException>()),
      );
      expect(adapter.requests.map((request) => request.path), [
        '/auth/social/google',
      ]);
      verifyNever(() => storage.delete(key: 'auth_token'));
    },
  );

  for (final refreshStatus in [200, 401]) {
    test(
      'a refresh returning $refreshStatus cannot restore a signed-out session',
      () async {
        final values = <String, String>{'auth_token': 'expired-token'};
        when(() => storage.read(key: any(named: 'key'))).thenAnswer(
          (call) async => values[call.namedArguments[#key] as String],
        );
        when(
          () => storage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((call) async {
          values[call.namedArguments[#key] as String] =
              call.namedArguments[#value] as String;
        });
        when(() => storage.delete(key: any(named: 'key')))
            .thenAnswer((call) async {
              values.remove(call.namedArguments[#key]);
            });
        final adapter = GatedRefreshAdapter(refreshStatus: refreshStatus);
        final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
          ..httpClientAdapter = adapter;
        dio.interceptors.addAll([
          AuthInterceptor(tokens),
          RefreshInterceptor(tokens, dio),
        ]);

        final failure = expectLater(
          dio.get<dynamic>('/protected'),
          throwsA(isA<DioException>()),
        );
        await adapter.refreshStarted.future;
        await tokens.clear();
        adapter.releaseRefresh.complete();
        await failure;

        expect(await tokens.readToken(), isNull);
        expect(values['auth_token'], isNull);
        expect(adapter.requests.map((request) => request.path), [
          '/protected',
          '/auth/refresh',
        ]);
      },
    );

    test(
      'a refresh returning $refreshStatus cannot replace a newer login',
      () async {
        final values = <String, String>{'auth_token': 'expired-token'};
        when(() => storage.read(key: any(named: 'key'))).thenAnswer(
          (call) async => values[call.namedArguments[#key] as String],
        );
        when(
          () => storage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((call) async {
          values[call.namedArguments[#key] as String] =
              call.namedArguments[#value] as String;
        });
        when(() => storage.delete(key: any(named: 'key')))
            .thenAnswer((call) async {
              values.remove(call.namedArguments[#key]);
            });
        final adapter = GatedRefreshAdapter(refreshStatus: refreshStatus);
        final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
          ..httpClientAdapter = adapter;
        dio.interceptors.addAll([
          AuthInterceptor(tokens),
          RefreshInterceptor(tokens, dio),
        ]);

        final failure = expectLater(
          dio.get<dynamic>('/protected'),
          throwsA(isA<DioException>()),
        );
        await adapter.refreshStarted.future;
        await tokens.persist(token: 'new-login-token');
        adapter.releaseRefresh.complete();
        await failure;

        expect(await tokens.readToken(), 'new-login-token');
        expect(values['auth_token'], 'new-login-token');
        expect(adapter.requests.map((request) => request.path), [
          '/protected',
          '/auth/refresh',
        ]);
      },
    );
  }

  test('an old request 401 cannot refresh or clear a newer session', () async {
    final values = <String, String>{'auth_token': 'expired-token'};
    when(() => storage.read(key: any(named: 'key'))).thenAnswer(
      (call) async => values[call.namedArguments[#key] as String],
    );
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((call) async {
      values[call.namedArguments[#key] as String] =
          call.namedArguments[#value] as String;
    });

    when(() => storage.delete(key: any(named: 'key'))).thenAnswer((call) async {
      values.remove(call.namedArguments[#key]);
    });
    final adapter = GatedUnauthorizedAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      ..httpClientAdapter = adapter;
    dio.interceptors.addAll([
      AuthInterceptor(tokens),
      RefreshInterceptor(tokens, dio),
    ]);

    final failure = expectLater(
      dio.get<dynamic>('/protected'),
      throwsA(isA<DioException>()),
    );
    await adapter.requestStarted.future;
    await tokens.persist(token: 'new-login-token');
    adapter.releaseRequest.complete();
    await failure;

    expect(await tokens.readToken(), 'new-login-token');
    expect(adapter.requests.map((request) => request.path), ['/protected']);
  });

  test(
    'a replay cannot switch accounts while its auth header is prepared',
    () async {
      final values = <String, String>{'auth_token': 'expired-token'};
      final adapter = GatedRefreshAdapter();
      final replayStarted = Completer<void>();
      final releaseReplay = Completer<void>();
      when(() => storage.read(key: any(named: 'key'))).thenAnswer((call) async {
        final key = call.namedArguments[#key] as String;
        if (key == 'device_name' && adapter.refreshFinished) {
          if (!replayStarted.isCompleted) replayStarted.complete();
          await releaseReplay.future;
        }
        return values[key];
      });
      when(
        () => storage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((call) async {
        values[call.namedArguments[#key] as String] =
            call.namedArguments[#value] as String;
      });
      when(() => storage.delete(key: any(named: 'key')))
          .thenAnswer((call) async {
            values.remove(call.namedArguments[#key]);
          });
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = adapter;
      dio.interceptors.addAll([
        AuthInterceptor(tokens),
        RefreshInterceptor(tokens, dio),
      ]);

      final failure = expectLater(
        dio.get<dynamic>('/protected'),
        throwsA(isA<DioException>()),
      );
      await adapter.refreshStarted.future;
      adapter.releaseRefresh.complete();
      await replayStarted.future;
      await tokens.persist(token: 'new-login-token');
      releaseReplay.complete();
      await failure;

      expect(await tokens.readToken(), 'new-login-token');
      expect(adapter.requests.map((request) => request.path), [
        '/protected',
        '/auth/refresh',
      ]);
    },
  );

  test(
    'a retry cannot send an old account request under a new login',
    () async {
      final values = <String, String>{'auth_token': 'expired-token'};
      when(() => storage.read(key: any(named: 'key'))).thenAnswer(
        (call) async => values[call.namedArguments[#key] as String],
      );
      when(
        () => storage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((call) async {
        values[call.namedArguments[#key] as String] =
            call.namedArguments[#value] as String;
      });
      when(() => storage.delete(key: any(named: 'key')))
          .thenAnswer((call) async {
            values.remove(call.namedArguments[#key]);
          });
      final adapter = RetryAfterSwitchAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = adapter;
      dio.interceptors.addAll([
        AuthInterceptor(tokens),
        RetryInterceptor(
          dio: dio,
          maxRetries: 1,
          baseDelay: const Duration(milliseconds: 100),
        ),
      ]);

      final failure = expectLater(
        dio.post<dynamic>(
          '/mutation',
          options: Options(headers: {'Idempotency-Key': 'same-operation'}),
        ),
        throwsA(isA<DioException>()),
      );
      await adapter.firstStarted.future;
      await tokens.persist(token: 'new-login-token');
      await failure;

      expect(await tokens.readToken(), 'new-login-token');
      expect(adapter.requests, hasLength(1));
    },
  );

  test(
    'a secure-storage failure settles all waiting refresh requests',
    () async {
      when(() => storage.delete(key: 'auth_token'))
          .thenThrow(StateError('secure storage unavailable'));
      final adapter = GatedRefreshAdapter(refreshStatus: 401);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = adapter;
      dio.interceptors.addAll([
        AuthInterceptor(tokens),
        RefreshInterceptor(tokens, dio),
      ]);

      final first = expectLater(
        dio.get<dynamic>('/first').timeout(const Duration(seconds: 2)),
        throwsA(isA<DioException>()),
      );
      await adapter.refreshStarted.future;
      final second = expectLater(
        dio.get<dynamic>('/second').timeout(const Duration(seconds: 2)),
        throwsA(isA<DioException>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      adapter.releaseRefresh.complete();
      await Future.wait([first, second]);
    },
  );

  test(
    'a replay failure surfaces that error but does NOT clear the session',
    () async {
      final adapter = ScriptedAdapter([
        _json({'message': 'expired'}, 401),
        _json(
          {
            'success': true,
            'data': {
              'token': 'fresh-token',
              'expires_at': '2027-01-01T00:00:00Z',
            },
          },
          200,
        ),
        _json({'message': 'boom'}, 500),
      ]);
      final dio = buildDio(adapter);

      await expectLater(
        dio.get<dynamic>('/quiz/attempts/7'),
        throwsA(isA<DioException>()),
      );
      // Rotation succeeded: the freshly stored token must survive a transient
      // failure on the replayed request.
      verifyNever(() => storage.delete(key: 'auth_token'));
      verify(() => storage.write(key: 'auth_token', value: 'fresh-token'))
          .called(1);
    },
  );

  test(
    'concurrent 401s share one rotation and both replays carry the new token',
    () async {
      final adapter = BurstAdapter();
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://api.example.com',
          headers: {'Authorization': 'Bearer expired-token'},
        ),
      )..httpClientAdapter = adapter;
      dio.interceptors.add(RefreshInterceptor(tokens, dio));

      final results = await Future.wait([
        dio.get<dynamic>('/quiz/attempts/7'),
        dio.get<dynamic>('/quiz/attempts/8'),
      ]);

      expect(results.map((r) => r.statusCode), [200, 200]);
      expect(adapter.refreshes, 1);
      final replays = adapter.requests.where(
        (r) => r.extra['skipAuthRefresh'] == true && r.path != '/auth/refresh',
      );
      expect(
        replays.length,
        greaterThanOrEqualTo(2),
        reason: 'both callers must be replayed; the invariant is one rotation',
      );
      expect(
        replays.map((r) => r.headers['Authorization']),
        everyElement('Bearer fresh-token'),
      );
      verify(() => storage.write(key: 'auth_token', value: 'fresh-token'))
          .called(1);
    },
  );

  test('401s arriving while queued requests replay are also settled', () async {
    final adapter = LateBurstAdapter();
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://api.example.com',
        headers: {'Authorization': 'Bearer expired-token'},
      ),
    )..httpClientAdapter = adapter;
    dio.interceptors.add(RefreshInterceptor(tokens, dio));

    final first = dio.get<dynamic>('/first');
    await adapter.firstReplayStarted.future;
    final second = dio.get<dynamic>('/second');
    await adapter.secondOriginal.future;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    adapter.firstReplayRelease.complete();
    await adapter.secondReplayStarted.future;
    final third = dio.get<dynamic>('/third');
    await adapter.thirdOriginal.future;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    adapter.secondReplayRelease.complete();

    final results = await Future.wait([first, second, third])
        .timeout(const Duration(seconds: 2));
    expect(results.map((result) => result.statusCode), [200, 200, 200]);
    expect(adapter.refreshes, 1);
  });

  test(
    'failed refresh clears the session and surfaces the original 401',
    () async {
      final adapter = ScriptedAdapter([
        _json({'message': 'expired'}, 401),
        _json({'message': 'refresh token revoked'}, 401),
      ]);
      final dio = buildDio(adapter);

      await expectLater(
        dio.get<dynamic>('/quiz/attempts/7'),
        throwsA(isA<DioException>()),
      );
      verify(() => storage.delete(key: 'auth_token')).called(1);
      // No replay after a failed rotation.
      expect(adapter.requests, hasLength(2));
    },
  );

  test(
    'non-401 errors pass through without touching the refresh endpoint',
    () async {
      final adapter = ScriptedAdapter([
        _json({'message': 'boom'}, 500),
      ]);
      final dio = buildDio(adapter);

      await expectLater(
        dio.get<dynamic>('/quiz/attempts/7'),
        throwsA(isA<DioException>()),
      );
      expect(adapter.requests, hasLength(1));
    },
  );
}
