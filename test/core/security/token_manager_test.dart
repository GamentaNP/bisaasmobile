import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:bisaasmobile/core/security/token_manager.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late MockFlutterSecureStorage mockStorage;
  late TokenManager tokenManager;

  setUp(() {
    mockStorage = MockFlutterSecureStorage();
    when(() => mockStorage.delete(key: 'auth_expires_at'))
        .thenAnswer((_) async {});
    // `_writeSession` also clears the device name when it is not supplied, so
    // an unstubbed call returns null where a Future is required.
    when(() => mockStorage.delete(key: 'device_name'))
        .thenAnswer((_) async {});
    tokenManager = TokenManager(storage: mockStorage);
  });

  group('TokenManager', () {
    test('readToken returns token from secure storage', () async {
      when(() => mockStorage.read(key: 'auth_token'))
          .thenAnswer((_) async => '1|test_token');

      final token = await tokenManager.readToken();
      expect(token, equals('1|test_token'));
      verify(() => mockStorage.read(key: 'auth_token')).called(1);
    });

    test('persist writes token and expiresAt to secure storage', () async {
      when(() => mockStorage.write(key: 'auth_token', value: 'token123'))
          .thenAnswer((_) async {});
      when(
        () => mockStorage.write(
          key: 'auth_expires_at',
          value: '2026-09-15T00:00:00Z',
        ),
      ).thenAnswer((_) async {});

      await tokenManager.persist(
        token: 'token123',
        expiresAt: '2026-09-15T00:00:00Z',
      );

      verify(() => mockStorage.write(key: 'auth_token', value: 'token123'))
          .called(1);
      verify(
        () => mockStorage.write(
          key: 'auth_expires_at',
          value: '2026-09-15T00:00:00Z',
        ),
      ).called(1);
    });

    test('a token without an expiry removes the previous expiry', () async {
      final values = <String, String>{
        'auth_expires_at': '2020-01-01T00:00:00Z',
      };
      when(
        () => mockStorage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((call) async {
        values[call.namedArguments[#key] as String] =
            call.namedArguments[#value] as String;
      });
      when(() => mockStorage.delete(key: any(named: 'key')))
          .thenAnswer((call) async {
            values.remove(call.namedArguments[#key]);
          });
      when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer(
        (call) async => values[call.namedArguments[#key] as String],
      );

      await tokenManager.persist(token: 'new-token');
      expect(values['auth_expires_at'], isNull);
      expect(await tokenManager.shouldRefresh(), isFalse);
    });

    test('clear deletes auth_token and auth_expires_at', () async {
      when(() => mockStorage.delete(key: 'auth_token'))
          .thenAnswer((_) async {});
      when(() => mockStorage.delete(key: 'auth_expires_at'))
          .thenAnswer((_) async {});

      await tokenManager.clear();

      verify(() => mockStorage.delete(key: 'auth_token')).called(1);
      verify(() => mockStorage.delete(key: 'auth_expires_at')).called(1);
    });

    test(
      'shouldRefresh returns true when expires_at is less than 7 days away',
      () async {
        final in3Days = DateTime.now()
            .add(const Duration(days: 3))
            .toIso8601String();
        when(() => mockStorage.read(key: 'auth_expires_at'))
            .thenAnswer((_) async => in3Days);

        final result = await tokenManager.shouldRefresh();
        expect(result, isTrue);
      },
    );

    test(
      'shouldRefresh returns false when expires_at is more than 7 days away',
      () async {
        final in15Days = DateTime.now()
            .add(const Duration(days: 15))
            .toIso8601String();
        when(() => mockStorage.read(key: 'auth_expires_at'))
            .thenAnswer((_) async => in15Days);

        final result = await tokenManager.shouldRefresh();
        expect(result, isFalse);
      },
    );
  });

  group('session notifications', () {
    // The go_router refreshListenable depends on these: without a notification
    // on persist/clear, a logout or a failed refresh leaves the user on a
    // protected screen until the next navigation.
    test('persist notifies listeners', () async {
      when(() => mockStorage.write(key: 'auth_token', value: 'token123'))
          .thenAnswer((_) async {});

      var notified = 0;
      tokenManager.addListener(() => notified++);

      await tokenManager.persist(token: 'token123');
      expect(notified, 1);
    });

    test('clear notifies listeners', () async {
      when(() => mockStorage.delete(key: 'auth_token'))
          .thenAnswer((_) async {});
      when(() => mockStorage.delete(key: 'auth_expires_at'))
          .thenAnswer((_) async {});

      var notified = 0;
      tokenManager.addListener(() => notified++);

      await tokenManager.clear();
      expect(notified, 1);
    });

    test('reading does not notify', () async {
      when(() => mockStorage.read(key: 'auth_token'))
          .thenAnswer((_) async => 'tok');

      var notified = 0;
      tokenManager.addListener(() => notified++);

      await tokenManager.readToken();
      expect(notified, 0);
    });
  });

  for (final signOut in [true, false]) {
    test(
      'a rotation already writing cannot override ${signOut ? 'logout' : 'a new login'}',
      () async {
        final values = <String, String>{'auth_token': 'old-token'};
        final writeStarted = Completer<void>();
        final releaseWrite = Completer<void>();
        when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer(
          (call) async => values[call.namedArguments[#key] as String],
        );
        when(
          () => mockStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((call) async {
          final key = call.namedArguments[#key] as String;
          final value = call.namedArguments[#value] as String;
          if (key == 'auth_token' && value == 'rotated-token') {
            writeStarted.complete();
            await releaseWrite.future;
          }
          values[key] = value;
        });
        when(() => mockStorage.delete(key: any(named: 'key')))
            .thenAnswer((call) async {
              values.remove(call.namedArguments[#key]);
            });
        expect(await tokenManager.readToken(), 'old-token');
        final rotation = tokenManager.persistRotatedIfCurrent(
          revision: tokenManager.sessionRevision,
          token: 'rotated-token',
        );
        await writeStarted.future;
        final change = signOut
            ? tokenManager.clear()
            : tokenManager.persist(token: 'new-token');
        releaseWrite.complete();

        expect(await rotation, isFalse);
        await change;
        expect(await tokenManager.readToken(), signOut ? isNull : 'new-token');
        expect(values['auth_token'], signOut ? isNull : 'new-token');
      },
    );
  }
}
