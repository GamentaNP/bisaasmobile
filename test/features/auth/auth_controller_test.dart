import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:bisaasmobile/core/network/api_exception.dart';
import 'package:bisaasmobile/core/security/token_manager.dart';
import 'package:bisaasmobile/features/auth/domain/entities/user.dart';
import 'package:bisaasmobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:bisaasmobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:bisaasmobile/features/auth/presentation/screens/register_screen.dart';
import 'package:bisaasmobile/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTokenManager extends Mock implements TokenManager {}

void main() {
  late MockAuthRepository mockAuthRepository;
  late MockTokenManager mockTokenManager;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    mockTokenManager = MockTokenManager();
  });

  group('AuthNotifier', () {
    test('builds initial state by fetching current user', () async {
      const user = User(
        id: 1,
        name: 'Test Engineer',
        email: 'engineer@bisaas.test',
      );
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => user);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
          tokenManagerProvider.overrideWithValue(mockTokenManager),
        ],
      );
      addTearDown(container.dispose);

      final userState = await container.read(authControllerProvider.future);
      expect(userState, equals(user));
    });

    test(
      'a transient cold-start failure is an error, not a sign-out',
      () async {
        when(() => mockAuthRepository.getCurrentUser()).thenThrow(
          const ApiException(
            statusCode: 503,
            code: ApiErrorCode.serviceUnavailable,
            message: 'Service unavailable',
          ),
        );

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepository),
            tokenManagerProvider.overrideWithValue(mockTokenManager),
          ],
        );
        addTearDown(container.dispose);

        await expectLater(
          container.read(authControllerProvider.future),
          throwsA(isA<ApiException>()),
        );
        expect(container.read(authControllerProvider).hasError, isTrue);
        expect(container.read(authControllerProvider).value, isNull);
      },
    );

    test('login updates user state upon success', () async {
      const user = User(
        id: 1,
        name: 'Test Engineer',
        email: 'engineer@bisaas.test',
      );
      when(() => mockTokenManager.readDeviceName())
          .thenAnswer((_) async => 'test-device');
      when(() => mockTokenManager.setDeviceName(any()))
          .thenAnswer((_) async {});
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => null);
      when(
        () => mockAuthRepository.login(
          email: 'engineer@bisaas.test',
          password: 'password123',
          deviceName: 'test-device',
        ),
      ).thenAnswer((_) async => user);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
          tokenManagerProvider.overrideWithValue(mockTokenManager),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(authControllerProvider.notifier);
      await notifier.login(
        email: 'engineer@bisaas.test',
        password: 'password123',
      );

      final currentState = container.read(authControllerProvider);
      expect(currentState.value, equals(user));
    });

    test('logout clears user state', () async {
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => null);
      when(() => mockAuthRepository.logout()).thenAnswer((_) async {});

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepository),
          tokenManagerProvider.overrideWithValue(mockTokenManager),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(authControllerProvider.notifier);
      await notifier.logout();

      final currentState = container.read(authControllerProvider);
      expect(currentState.value, isNull);
    });
  });

  testWidgets(
    'registration awaiting verification opens sign-in with a notice',
    (tester) async {
      when(() => mockTokenManager.readDeviceName())
          .thenAnswer((_) async => 'test-device');
      when(() => mockAuthRepository.getCurrentUser())
          .thenAnswer((_) async => null);
      when(
        () => mockAuthRepository.register(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          passwordConfirmation: any(named: 'passwordConfirmation'),
          deviceName: any(named: 'deviceName'),
        ),
      ).thenAnswer((_) async => null);
      final router = GoRouter(
        initialLocation: '/register',
        routes: [
          GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
          GoRoute(
            path: '/login',
            builder: (_, state) => Scaffold(body: Text(state.extra! as String)),
          ),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('home')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepository),
            tokenManagerProvider.overrideWithValue(mockTokenManager),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'Test User');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'test@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'password123');
      await tester.enterText(find.byType(TextFormField).at(3), 'password123');
      await tester.ensureVisible(find.text('CREATE ACCOUNT'));
      await tester.tap(find.text('CREATE ACCOUNT'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Account created. Check your email and verify it before signing in.',
        ),
        findsOneWidget,
      );
      expect(find.text('home'), findsNothing);
    },
  );
}
