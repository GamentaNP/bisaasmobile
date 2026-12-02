import 'dart:async';

import 'package:bisaasmobile/core/network/api_failure.dart';
import 'package:bisaasmobile/core/security/tenant_store.dart';
import 'package:bisaasmobile/core/security/token_manager.dart';
import 'package:bisaasmobile/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:bisaasmobile/features/auth/data/datasources/social_sign_in_gateway.dart';
import 'package:bisaasmobile/features/auth/data/models/auth_response_dto.dart';
import 'package:bisaasmobile/features/auth/data/models/user_dto.dart';
import 'package:bisaasmobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRemoteDataSource extends Mock implements AuthRemoteDataSource {}

class MockTokenManager extends Mock implements TokenManager {}

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

/// Records sign-out calls so the repository's best-effort platform cleanup
/// can be asserted without a device.
class RecordingGateway implements SocialSignInGateway {
  final List<SocialProvider> signOutCalls = [];

  @override
  Future<bool> isAvailable(SocialProvider provider) async => false;

  @override
  Future<SocialIdToken?> signIn(SocialProvider provider) async => null;

  @override
  Future<void> signOut(SocialProvider provider) async {
    signOutCalls.add(provider);
  }
}

void main() {
  const responseWithUser = AuthResponseDto(
    token: 'pat-1',
    expiresAt: '2026-11-01T00:00:00+00:00',
    user: UserDto(id: 7, name: 'Bishwo', email: 'a@b.test'),
  );
  const responseWithoutUser = AuthResponseDto(token: 'pat-1');

  late MockAuthRemoteDataSource remote;
  late MockTokenManager tokens;
  late RecordingGateway gateway;
  late _MockSecureStorage tenantStorage;
  late TenantStore tenants;
  late AuthRepositoryImpl repo;

  setUp(() {
    remote = MockAuthRemoteDataSource();
    tokens = MockTokenManager();
    gateway = RecordingGateway();
    tenantStorage = _MockSecureStorage();
    when(() => tenantStorage.delete(key: 'selected_tenant_id'))
        .thenAnswer((_) async {});
    tenants = TenantStore(storage: tenantStorage);
    repo = AuthRepositoryImpl(
      remoteDataSource: remote,
      tokenManager: tokens,
      socialSignInGateway: gateway,
      tenantStore: tenants,
    );

    when(
      () => tokens.persist(
        token: any(named: 'token'),
        expiresAt: any(named: 'expiresAt'),
        deviceName: any(named: 'deviceName'),
      ),
    ).thenAnswer((_) async {});
    when(() => tokens.clear()).thenAnswer((_) async {});
  });

  group('login', () {
    test('a login without a token is a contract violation', () async {
      when(
        () => remote.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
          deviceName: any(named: 'deviceName'),
        ),
      ).thenAnswer(
        (_) async => AuthResponseDto.fromJson({
          'token': null,
          'user': {'id': 7, 'name': 'Me', 'email': 'm@b.test'},
        }),
      );

      await expectLater(
        repo.login(email: 'm@b.test', password: 'secret', deviceName: 'd'),
        throwsA(isA<ContractViolation>()),
      );
      verifyNever(
        () => tokens.persist(
          token: any(named: 'token'),
          expiresAt: any(named: 'expiresAt'),
          deviceName: any(named: 'deviceName'),
        ),
      );
    });

    test('returns the user the response carried', () async {
      when(
        () => remote.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
          deviceName: any(named: 'deviceName'),
        ),
      ).thenAnswer((_) async => responseWithUser);

      final user = await repo.login(
        email: 'a@b.test',
        password: 'secret',
        deviceName: 'd',
      );

      expect(user.id, 7);
      verify(
        () => tokens.persist(
          token: 'pat-1',
          expiresAt: '2026-11-01T00:00:00+00:00',
          deviceName: 'd',
        ),
      ).called(1);
    });

    test('falls back to /me when the response omitted the user', () async {
      when(
        () => remote.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
          deviceName: any(named: 'deviceName'),
        ),
      ).thenAnswer((_) async => responseWithoutUser);
      when(() => remote.getCurrentUser()).thenAnswer(
        (_) async => const UserDto(id: 9, name: 'Me', email: 'm@b.test'),
      );

      final user = await repo.login(
        email: 'a@b.test',
        password: 'secret',
        deviceName: 'd',
      );

      expect(user.id, 9);
    });

    test(
      'a token with no user anywhere is contract drift, not User(id: 0)',
      () async {
        when(
          () => remote.login(
            email: any(named: 'email'),
            password: any(named: 'password'),
            deviceName: any(named: 'deviceName'),
          ),
        ).thenAnswer((_) async => responseWithoutUser);
        when(() => remote.getCurrentUser()).thenAnswer((_) async => null);

        await expectLater(
          repo.login(email: 'a@b.test', password: 'secret', deviceName: 'd'),
          throwsA(isA<ContractViolation>()),
        );
      },
    );
  });

  test('a proactive refresh does not restore a signed-out session', () async {
    final values = <String, String>{
      'auth_token': 'old-token',
      'auth_expires_at': DateTime.now()
          .add(const Duration(days: 1))
          .toIso8601String(),
      'device_name': 'phone',
    };
    final storage = _MockSecureStorage();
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
    final realTokens = TokenManager(storage: storage);
    final realRepo = AuthRepositoryImpl(
      remoteDataSource: remote,
      tokenManager: realTokens,
      socialSignInGateway: gateway,
      tenantStore: tenants,
    );
    final started = Completer<void>();
    final refresh = Completer<AuthResponseDto>();
    when(() => remote.refresh(deviceName: 'phone', sessionRevision: 0))
        .thenAnswer((_) {
          started.complete();
          return refresh.future;
        });

    final currentUser = realRepo.getCurrentUser();
    await started.future;
    await realTokens.clear();
    refresh.complete(const AuthResponseDto(token: 'rotated-token'));

    expect(await currentUser, isNull);
    expect(await realTokens.readToken(), isNull);
    verifyNever(() => remote.getCurrentUser());
  });

  group('register', () {
    test(
      'verification-required registration does not create a session',
      () async {
        when(
          () => remote.register(
            name: any(named: 'name'),
            email: any(named: 'email'),
            password: any(named: 'password'),
            passwordConfirmation: any(named: 'passwordConfirmation'),
            deviceName: any(named: 'deviceName'),
          ),
        ).thenAnswer(
          (_) async => AuthResponseDto.fromJson({
            'token': null,
            'token_type': null,
            'expires_at': null,
            'user': {'id': 7, 'name': 'Me', 'email': 'm@b.test'},
          }),
        );

        final result = await repo.register(
          name: 'Me',
          email: 'm@b.test',
          password: 'secret',
          passwordConfirmation: 'secret',
          deviceName: 'd',
        );

        expect(result, isNull);
        verifyNever(
          () => tokens.persist(
            token: any(named: 'token'),
            expiresAt: any(named: 'expiresAt'),
            deviceName: any(named: 'deviceName'),
          ),
        );
        verifyNever(() => remote.getCurrentUser());
      },
    );

    test(
      'registration without token or user is a contract violation',
      () async {
        when(
          () => remote.register(
            name: any(named: 'name'),
            email: any(named: 'email'),
            password: any(named: 'password'),
            passwordConfirmation: any(named: 'passwordConfirmation'),
            deviceName: any(named: 'deviceName'),
          ),
        ).thenAnswer((_) async => AuthResponseDto.fromJson({'token': null}));

        await expectLater(
          repo.register(
            name: 'Me',
            email: 'm@b.test',
            password: 'secret',
            passwordConfirmation: 'secret',
            deviceName: 'd',
          ),
          throwsA(isA<ContractViolation>()),
        );
      },
    );

    test('asks /me when the response omitted the user', () async {
      when(
        () => remote.register(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          passwordConfirmation: any(named: 'passwordConfirmation'),
          deviceName: any(named: 'deviceName'),
        ),
      ).thenAnswer((_) async => responseWithoutUser);
      when(() => remote.getCurrentUser()).thenAnswer(
        (_) async => const UserDto(id: 9, name: 'Me', email: 'm@b.test'),
      );

      final user = await repo.register(
        name: 'Me',
        email: 'm@b.test',
        password: 'secret',
        passwordConfirmation: 'secret',
        deviceName: 'd',
      );

      expect(user?.id, 9);
    });

    test('no user in the register response or /me is contract drift', () async {
      when(
        () => remote.register(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          passwordConfirmation: any(named: 'passwordConfirmation'),
          deviceName: any(named: 'deviceName'),
        ),
      ).thenAnswer((_) async => responseWithoutUser);
      when(() => remote.getCurrentUser()).thenAnswer((_) async => null);

      await expectLater(
        repo.register(
          name: 'Me',
          email: 'm@b.test',
          password: 'secret',
          passwordConfirmation: 'secret',
          deviceName: 'd',
        ),
        throwsA(isA<ContractViolation>()),
      );
    });
  });

  group('logout', () {
    test(
      'clears the token, the cache path and the platform SDK session',
      () async {
        when(() => remote.logout()).thenAnswer((_) async {});

        await repo.logout();

        verify(() => tokens.clear()).called(1);
        expect(gateway.signOutCalls, [SocialProvider.google]);
      },
    );

    test('clears the token even when the server call fails', () async {
      when(() => remote.logout()).thenThrow(Exception('offline'));

      // The server error still reaches the caller — cleanup happens in the
      // finally block, then the failure propagates.
      await expectLater(repo.logout(), throwsA(anything));

      verify(() => tokens.clear()).called(1);
      expect(gateway.signOutCalls, [SocialProvider.google]);
    });

    test('clears the organization selection with the session', () async {
      // The next user of this device must not inherit an assertion. A stale
      // tenant id against a credential stamped with another (or no) tenant is
      // a guaranteed TENANT_MISMATCH — or, worse, a request into the wrong
      // organization if the membership happens to back it.
      when(() => remote.logout()).thenAnswer((_) async {});

      await repo.logout();

      verify(() => tenantStorage.delete(key: 'selected_tenant_id')).called(1);
      expect(await tenants.read(), isNull);
    });

    test('a failing SDK sign-out still clears the local session', () async {
      when(() => remote.logout()).thenAnswer((_) async {});
      final failingGateway = _ThrowingGateway();
      final repo2 = AuthRepositoryImpl(
        remoteDataSource: remote,
        tokenManager: tokens,
        socialSignInGateway: failingGateway,
        tenantStore: tenants,
      );

      await repo2.logout();

      verify(() => tokens.clear()).called(1);
    });
  });

  group('resetPassword', () {
    test('clears the local session — the server revoked every token', () async {
      when(
        () => remote.resetPassword(
          token: any(named: 'token'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          passwordConfirmation: any(named: 'passwordConfirmation'),
        ),
      ).thenAnswer((_) async {});

      await repo.resetPassword(
        token: 't',
        email: 'a@b.test',
        password: 'new-secret',
        passwordConfirmation: 'new-secret',
      );

      verify(() => tokens.clear()).called(1);
    });
  });
}

class _ThrowingGateway implements SocialSignInGateway {
  @override
  Future<bool> isAvailable(SocialProvider provider) async => false;

  @override
  Future<SocialIdToken?> signIn(SocialProvider provider) async => null;

  @override
  Future<void> signOut(SocialProvider provider) async {
    throw StateError('sdk broken');
  }
}
