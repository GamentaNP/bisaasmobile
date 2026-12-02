/// go_router with auth guard + deep-link handling.
/// All route names are version-agnostic; API versioning is in ApiConfig, not router.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/security/token_manager.dart';
import '../../features/ai_settings/presentation/screens/ai_keys_screen.dart';
import '../../features/ai_settings/presentation/screens/ai_usage_screen.dart';
import '../../features/analytics/presentation/screens/analytics_overview_screen.dart';
import '../../features/feed/presentation/screens/feed_screen.dart';
import '../../features/hall_of_fame/presentation/screens/hall_of_fame_screen.dart';
import '../../features/review/presentation/screens/attempt_review_screen.dart';
import '../../features/review/presentation/screens/review_due_screen.dart';
// Final learner-read gap closure (MOBILE_API_INTEGRATION_GUIDE §9.5).
import '../../features/battle/presentation/screens/battle_room_detail_screen.dart';
import '../../features/learning/presentation/screens/knowledge_atom_detail_screen.dart';
import '../../features/onboarding/presentation/screens/profile_onboarding_status_screen.dart';
import '../../features/profile/presentation/screens/creator_application_status_screen.dart';
import '../../features/social/presentation/screens/sandbox_attempt_results_screen.dart';
import '../../features/store/presentation/screens/marketplace_product_detail_screen.dart';
// Batch 2 learner reads (MOBILE_API_INTEGRATION_GUIDE §9.5).
import '../../features/gamification/presentation/screens/reward_center_screen.dart';
import '../../features/library/presentation/screens/resource_hub_screen.dart';
import '../../features/past_papers/presentation/screens/past_paper_detail_screen.dart';
import '../../features/past_papers/presentation/screens/past_papers_screen.dart';
import '../../features/profile/presentation/screens/profile_compare_screen.dart';
import '../../features/profile/presentation/screens/public_profile_screen.dart';
import '../../features/social/presentation/screens/impact_leaders_screen.dart';
import '../../features/word_bank/presentation/screens/word_bank_screen.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/arcade/domain/entities/arcade_mode.dart';
import '../../features/arcade/presentation/screens/arcade_hub_screen.dart';
import '../../features/arcade/presentation/screens/arcade_play_screen.dart';
import '../../features/arcade/presentation/screens/arcade_result_screen.dart';
import '../../features/battle/presentation/screens/battle_arena_screen.dart';
import '../../features/battle/presentation/screens/battle_matchmaking_screen.dart';
import '../../features/battle/presentation/screens/battle_result_screen.dart';
import '../../features/calculator/presentation/screens/calculator_browser_screen.dart';
import '../../features/calculator/presentation/screens/calculator_detail_screen.dart';
import '../../features/calculator/presentation/screens/calculator_history_screen.dart';
import '../../features/courses/presentation/screens/courses_screen.dart';
import '../../features/economy/presentation/economy_screen.dart';
import '../../features/economy/presentation/screens/wallet_screen.dart';
import '../../features/gamification/presentation/screens/achievements_screen.dart';
import '../../features/gamification/presentation/screens/rewards_screen.dart';
import '../../features/game/presentation/screens/game_world_map_screen.dart';
import '../../features/game/presentation/screens/game_worlds_screen.dart';
import '../../features/game/presentation/screens/missions_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/learning/presentation/screens/learning_home_screen.dart';
import '../../features/learning/presentation/screens/learning_tracks_screen.dart';
import '../../features/learning/presentation/screens/learning_today_screen.dart';
import '../../features/learning/presentation/screens/learning_goal_detail_screen.dart';
import '../../features/learning/presentation/screens/reviews_due_screen.dart';
import '../../features/practice/presentation/screens/practice_browser_screen.dart';
import '../../features/practice/presentation/screens/practice_session_screen.dart';
import '../../features/coaching/presentation/screens/coaching_dashboard_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/notifications/presentation/screens/notification_settings_screen.dart';
import '../../features/downloads/presentation/screens/downloads_screen.dart';
import '../../features/psc/presentation/psc_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../../features/social/presentation/screens/social_share_screen.dart';
import '../../features/social/presentation/social_screen.dart';
import '../../features/eice/presentation/eice_screen.dart';
import '../../features/store/presentation/screens/premium_store_screen.dart';
import '../../features/store/presentation/screens/wardrobe_screen.dart';
import '../../features/tutor/presentation/screens/tutor_chat_screen.dart';
import '../../features/tutor/presentation/screens/tutor_onboarding_screen.dart';
import '../../features/tutor/presentation/screens/tutor_plan_screen.dart';
import '../../features/library/presentation/screens/library_browser_screen.dart';
import '../../core/consent/consent_screens.dart';
import '../../features/book/presentation/screens/book_reader_screen.dart';
import '../../features/book/presentation/screens/book_screens.dart';
import '../../features/numericals/presentation/numerical_practice_screen.dart';
import '../../features/privacy/presentation/privacy_data_screen.dart';
import '../../features/library/presentation/screens/library_detail_screen.dart';
import '../../features/syllabus/presentation/screens/syllabus_tree_screen.dart';
import '../../features/syllabus/presentation/screens/syllabus_versions_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/quiz/presentation/quiz_home_page.dart';
import '../../features/quiz/presentation/screens/quiz_attempt_screen.dart';
import '../../features/quiz/presentation/screens/quiz_browser_screen.dart';
import '../../features/quiz/presentation/screens/quiz_funnel_screen.dart';
import '../../features/quiz/presentation/screens/quiz_intro_screen.dart';
import '../../features/quiz/presentation/screens/quiz_reviews_due_screen.dart';
import '../../features/quiz/presentation/screens/quiz_result_route.dart';
import '../../features/quiz/presentation/screens/quiz_review_screen.dart';
import '../../features/organization/presentation/screens/organization_switcher_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/streak/presentation/screens/streak_screen.dart';
import '../../features/leaderboard/presentation/screens/leaderboard_screen.dart';
import '../../features/contests/presentation/screens/contests_screen.dart';
import '../../features/contests/presentation/screens/contest_detail_screen.dart';
import '../../features/live_events/presentation/screens/live_events_screen.dart';
import '../../features/live_events/presentation/screens/live_event_detail_screen.dart';
import 'deep_link_handler.dart';
import 'route_guards.dart';
import 'package:flutter/foundation.dart';

import 'route_names.dart';
import 'shell_router.dart';
import '../localization/l10n.dart';
import '../../l10n/app_localizations.dart';

class AppRouter {
  AppRouter(this._tokens);
  final TokenManager _tokens;

  late final GoRouter router = GoRouter(
    initialLocation: '/',
    // Route transitions in a release log are pure noise and can leak
    // screen names into device logs — debug builds only.
    debugLogDiagnostics: kDebugMode,
    // The token manager notifies on persist/clear, so a logout or a failed
    // mid-session refresh re-runs the guard immediately instead of waiting
    // for the next navigation to discover the dead token.
    refreshListenable: _tokens,
    redirect: (context, state) => RouteGuards.authGuard(context, state, _tokens),
    routes: [
      GoRoute(
        path: '/',
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        name: RouteNames.login,
        builder: (context, state) => LoginPage(
          // After a reset the server has revoked every session, so the user must
          // sign in again. Accept the message from either `extra` (in-app
          // navigation) or `?reset=1` (a re-opened link) so the confirmation is
          // never silently dropped.
          notice: switch (state.extra) {
            final String s => s,
            _ when state.uri.queryParameters['reset'] == '1' =>
              appL10n().authPasswordUpdatedNotice,
            _ => null,
          },
        ),
      ),
      GoRoute(
        path: '/register',
        name: RouteNames.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        name: RouteNames.forgotPassword,
        builder: (context, state) => ForgotPasswordScreen(
          // Deep links: lovemcq://reset-password?email=... (civilcal:// alias too)
          initialEmail: state.uri.queryParameters['email'],
        ),
      ),
      GoRoute(
        // Reached from lovemcq://reset-password?token=...&email=... and from
        // the emailed https://lovemcq.com/reset-password?token=... link.
        //
        // This route did not exist, so the deep-link handler pointed the token
        // at /forgot-password, which has no token parameter — the token was
        // discarded and the user was asked to request another email, forever.
        path: '/reset-password',
        name: RouteNames.resetPassword,
        builder: (context, state) => ResetPasswordScreen(
          token: state.uri.queryParameters['token'],
          email: state.uri.queryParameters['email'],
        ),
      ),
      GoRoute(
        path: '/onboarding',
        name: RouteNames.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),

      // 5-tab StatefulShellRoute
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          // Branch 0: Home
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                name: RouteNames.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          // Branch 1: Quiz / Practice
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/quiz',
                name: RouteNames.quiz,
                builder: (context, state) => const QuizHomePage(),
                routes: [
                  // Server-driven catalog: GET /api/v1/quiz
                  GoRoute(
                    path: 'browse',
                    name: 'quiz-browse',
                    builder: (context, state) => const QuizBrowserScreen(),
                  ),
                  // Unified quiz SRS queue (not the Learning atom queue).
                  // A static segment so it wins over `:slug` below.
                  GoRoute(
                    path: 'reviews',
                    name: 'quiz-reviews',
                    builder: (context, state) => const QuizReviewsDueScreen(),
                  ),
                  // Tier A learner reads (MOBILE_API_INTEGRATION_GUIDE §9.4).
                  // Static segments so they win over `:slug` below. All five
                  // are authenticated tenant-scoped GETs under /api/v1/quiz.
                  GoRoute(
                    path: 'feed',
                    name: 'quiz-feed',
                    builder: (context, state) => const FeedScreen(),
                  ),
                  GoRoute(
                    path: 'hall-of-fame',
                    name: 'quiz-hall-of-fame',
                    builder: (context, state) => const HallOfFameScreen(),
                  ),
                  GoRoute(
                    path: 'analytics',
                    name: 'quiz-analytics',
                    builder: (context, state) => const AnalyticsOverviewScreen(),
                  ),
                  GoRoute(
                    path: 'review/due',
                    name: 'quiz-review-due',
                    builder: (context, state) => const ReviewDueScreen(),
                  ),
                  GoRoute(
                    path: 'attempt/:attemptId/review',
                    name: 'quiz-attempt-review',
                    builder: (context, state) => AttemptReviewScreen(
                      attemptId: int.tryParse(state.pathParameters['attemptId'] ?? '') ?? 0,
                    ),
                  ),
                  // Batch 2 learner reads (§9.5). Static segments so they win
                  // over the `:slug` attempt route below.
                  GoRoute(
                    path: 'past-papers',
                    name: 'quiz-past-papers',
                    builder: (context, state) => const PastPapersScreen(),
                  ),
                  GoRoute(
                    path: 'past-papers/:paperId',
                    name: 'quiz-past-paper-detail',
                    builder: (context, state) => PastPaperDetailScreen(
                      paperId: int.tryParse(state.pathParameters['paperId'] ?? '') ?? 0,
                    ),
                  ),
                  GoRoute(
                    path: 'word-bank',
                    name: 'quiz-word-bank',
                    builder: (context, state) => const WordBankScreen(),
                  ),
                  GoRoute(
                    path: 'resources',
                    name: 'quiz-resources',
                    builder: (context, state) => const ResourceHubScreen(),
                  ),
                  GoRoute(
                    path: 'intro/:id',
                    name: 'quiz-intro',
                    builder: (context, state) => QuizIntroScreen(
                      quizId: state.pathParameters['id']!,
                      categoryId: state.uri.queryParameters['category'],
                    ),
                  ),
                  // Attempt: /quiz/attempt/:attemptId OR legacy /quiz/:slug
                  GoRoute(
                    path: 'attempt/:attemptId',
                    name: 'quiz-attempt-resume',
                    builder: (context, state) {
                      final aid = state.pathParameters['attemptId']!;
                      return QuizAttemptScreen(
                        quizId: aid,
                        attemptId: aid,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':slug',
                    name: RouteNames.quizAttempt,
                    builder: (context, state) => QuizAttemptScreen(
                      quizId: state.pathParameters['slug']!,
                      categoryId:
                          int.tryParse(state.uri.queryParameters['category'] ?? ''),
                    ),
                  ),
                  // Result + Review (deep-linkable, go_router-aware).
                  // `result` resolves to the live result screen when the quiz
                  // controller still holds this finished attempt, and to the
                  // review screen otherwise (deep link / cold start / reload).
                  GoRoute(
                    path: 'attempt/:attemptId/result',
                    name: RouteNames.quizResult,
                    builder: (context, state) => QuizResultRoute(
                      attemptId: state.pathParameters['attemptId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'review',
                        name: 'quiz-review',
                        builder: (context, state) => QuizReviewScreen(
                          attemptId: state.pathParameters['attemptId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // Branch 2: Calculators
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calculators',
                name: RouteNames.calculators,
                builder: (context, state) => const CalculatorBrowserScreen(),
                routes: [
                  GoRoute(
                    path: ':domain/:slug',
                    name: RouteNames.calculator,
                    builder: (context, state) => CalculatorDetailScreen(
                      domain: state.pathParameters['domain']!,
                      slug: state.pathParameters['slug']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'history',
                        name: 'calculator-history',
                        builder: (context, state) => CalculatorHistoryScreen(
                          domain: state.pathParameters['domain']!,
                          slug: state.pathParameters['slug']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // Branch 3: Courses
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/courses',
                name: RouteNames.courses,
                builder: (context, state) => const CoursesScreen(),
              ),
            ],
          ),
          // Branch 4: Profile
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                name: RouteNames.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // Full screen routes pushed above shell
      GoRoute(
        path: '/battle',
        name: RouteNames.battle,
        builder: (context, state) => const BattleArenaScreen(),
        routes: [
          GoRoute(
            path: 'matchmaking',
            name: RouteNames.battleMatchmaking,
            builder: (context, state) => const BattleMatchmakingScreen(),
          ),
          GoRoute(
            path: 'result',
            name: RouteNames.battleResult,
            builder: (context, state) => const BattleResultScreen(),
          ),
        ],
      ),
      // Arcade — three server-backed run modes. Full-screen like Battle: a
      // run has its own timer and must not share the tab shell's chrome.
      GoRoute(
        path: '/arcade',
        name: RouteNames.arcade,
        builder: (context, state) => const ArcadeHubScreen(),
        routes: [
          GoRoute(
            path: 'play',
            name: RouteNames.arcadePlay,
            builder: (context, state) => ArcadePlayScreen(
              mode: state.extra is ArcadeMode ? state.extra! as ArcadeMode : null,
            ),
          ),
          GoRoute(
            path: 'result',
            name: RouteNames.arcadeResult,
            builder: (context, state) => const ArcadeResultScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        name: RouteNames.settings,
        builder: (context, state) => const SettingsScreen(),
        routes: [
          // The switch is only offered when a truthful list exists; the screen
          // itself renders an "unavailable" state for a deep link that arrives
          // without one, rather than an empty switcher.
          GoRoute(
            path: 'organization',
            name: RouteNames.organization,
            builder: (context, state) => const OrganizationSwitcherScreen(),
          ),
          GoRoute(
            path: 'notifications',
            name: RouteNames.notificationSettings,
            builder: (context, state) => const NotificationSettingsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/ai/usage',
        name: RouteNames.aiUsage,
        builder: (context, state) => const AiUsageScreen(),
      ),
      GoRoute(
        path: '/ai/keys',
        name: RouteNames.aiKeys,
        builder: (context, state) => const AiKeysScreen(),
      ),
      GoRoute(
        path: '/achievements',
        name: RouteNames.achievements,
        builder: (context, state) => const AchievementsScreen(),
      ),
      GoRoute(
        path: '/learning',
        name: RouteNames.learning,
        builder: (context, state) => const LearningHomeScreen(),
      ),
      GoRoute(
        path: '/learning/tracks',
        name: RouteNames.learningTracks,
        builder: (context, state) => const LearningTracksScreen(),
      ),
      GoRoute(
        path: '/learning/today',
        name: RouteNames.learningToday,
        builder: (context, state) => const LearningTodayScreen(),
      ),
      GoRoute(
        path: '/learning/goals/:id',
        name: RouteNames.learningGoalDetail,
        builder: (context, state) => LearningGoalDetailScreen(goalId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/learning/reviews',
        name: RouteNames.learningReviews,
        builder: (context, state) => const ReviewsDueScreen(),
      ),
      GoRoute(
        path: '/quiz/funnel',
        name: RouteNames.quizFunnel,
        builder: (context, state) => const QuizFunnelScreen(),
      ),
      GoRoute(
        path: '/practice',
        name: RouteNames.practice,
        builder: (context, state) => const PracticeBrowserScreen(),
      ),
      GoRoute(
        path: '/practice/session',
        name: RouteNames.practiceSession,
        builder: (context, state) {
          final args = state.extra as PracticeSessionArgs?;
          if (args == null) return const PracticeBrowserScreen();
          return PracticeSessionScreen(args: args);
        },
      ),
      GoRoute(
        path: '/game/missions',
        name: RouteNames.gameMissions,
        builder: (context, state) => const MissionsScreen(),
      ),
      GoRoute(
        path: '/game/worlds',
        name: RouteNames.gameWorlds,
        builder: (context, state) => const GameWorldsScreen(),
      ),
      GoRoute(
        path: '/game/world/:slug',
        name: RouteNames.gameWorld,
        builder: (context, state) =>
            GameWorldMapScreen(worldSlug: state.pathParameters['slug']!),
      ),
      GoRoute(path: '/eice', name: RouteNames.eice, builder: (context, state) => const EiceScreen()),
      GoRoute(path: '/psc', name: RouteNames.psc, builder: (context, state) => const PscScreen()),
      GoRoute(path: '/rewards', name: RouteNames.rewards, builder: (context, state) => const RewardsScreen()),
      GoRoute(path: '/social', name: RouteNames.social, builder: (context, state) => const SocialScreen()),
      GoRoute(
        path: '/social/share/:token',
        name: RouteNames.socialShare,
        builder: (context, state) => SocialShareScreen(
          token: state.pathParameters['token'] ?? '',
        ),
      ),
      GoRoute(path: '/economy', name: RouteNames.economy, builder: (context, state) => const EconomyScreen()),
      GoRoute(path: '/economy/wallet', name: RouteNames.economyWallet, builder: (context, state) => const WalletScreen()),
      GoRoute(path: '/store', name: RouteNames.store, builder: (context, state) => const PremiumStoreScreen()),
      GoRoute(path: '/store/wardrobe', name: RouteNames.wardrobe, builder: (context, state) => const WardrobeScreen()),
      GoRoute(
        path: '/search',
        name: RouteNames.search,
        builder: (context, state) => SearchScreen(
          initialQuery: state.uri.queryParameters['query'] ?? '',
        ),
      ),
      GoRoute(path: '/notifications', name: RouteNames.notifications, builder: (context, state) => const NotificationsScreen()),
      GoRoute(path: '/downloads', name: RouteNames.downloads, builder: (context, state) => const DownloadsScreen()),
      GoRoute(
        path: '/library',
        name: RouteNames.library,
        builder: (context, state) => const LibraryBrowserScreen(),
      ),
      GoRoute(
        path: '/library/:slug',
        name: RouteNames.libraryDetail,
        builder: (context, state) => LibraryDetailScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/privacy',
        name: RouteNames.privacy,
        builder: (context, state) => const PrivacySettingsScreen(),
      ),
      GoRoute(
        path: '/privacy/data',
        name: RouteNames.privacyData,
        builder: (context, state) => const PrivacyDataScreen(),
      ),
      // Book Engine — 25 verified routes under /books/* (public) and /book/*
      // (authenticated). The catalog is outside auth:sanctum server-side.
      GoRoute(
        path: '/books',
        name: RouteNames.books,
        builder: (context, state) => const BookCatalogScreen(),
      ),
      GoRoute(
        path: '/books/:slug',
        name: RouteNames.bookDetail,
        builder: (context, state) => BookDetailScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/books/:slug/read',
        name: RouteNames.bookReader,
        builder: (context, state) {
          final q = state.uri.queryParameters;
          return BookReaderScreen(
            slug: state.pathParameters['slug']!,
            bookId: int.tryParse(q['book'] ?? '') ?? 0,
            topicId: int.tryParse(q['topic'] ?? '') ?? 0,
            startPage: int.tryParse(q['page'] ?? '') ?? 1,
          );
        },
      ),
      GoRoute(
        path: '/numericals/:id/practice',
        name: RouteNames.numericalPractice,
        builder: (context, state) => NumericalPracticeScreen(
          numericalId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      // Syllabus Engine — 22 verified routes under /syllabi/* and /me/syllabi/*.
      // The catalog group is public server-side (`withoutMiddleware('auth:sanctum')`),
      // so this stays reachable signed out.
      GoRoute(
        path: '/syllabus',
        name: RouteNames.syllabus,
        builder: (context, state) => const SyllabusVersionsScreen(),
      ),
      GoRoute(
        path: '/syllabus/:versionId',
        name: RouteNames.syllabusTree,
        builder: (context, state) =>
            SyllabusTreeScreen(versionPublicId: state.pathParameters['versionId']!),
      ),
      // Tutor (AI Tutor) — 12 verified routes under /learning/ai-tutor/*
      GoRoute(
        path: '/tutor/chat',
        name: RouteNames.tutorChat,
        builder: (context, state) => const TutorChatScreen(),
      ),
      GoRoute(
        path: '/tutor/plan',
        name: RouteNames.tutorPlan,
        builder: (context, state) => const TutorPlanScreen(),
      ),
      GoRoute(
        path: '/tutor/onboarding',
        name: RouteNames.tutorOnboarding,
        builder: (context, state) => const TutorOnboardingScreen(),
      ),
      // Legacy alias: /tutor → chat
      GoRoute(
        path: '/tutor',
        redirect: (context, state) => '/tutor/chat',
      ),
      // Coaching (EICE) — aggregates tutor + learning; tolerant to missing surfaces
      GoRoute(
        path: '/coaching',
        name: RouteNames.coaching,
        builder: (context, state) => CoachingDashboardScreen(goalId: state.uri.queryParameters['goal']),
      ),
      // Streak + Leaderboard + Contests + Live Events — Part 4 (WO-4)
      GoRoute(
        path: '/streak',
        name: RouteNames.streak,
        builder: (context, state) => const StreakScreen(),
      ),
      GoRoute(
        path: '/leaderboard',
        name: RouteNames.leaderboard,
        builder: (context, state) => const LeaderboardScreen(),
      ),
      GoRoute(
        path: '/contests',
        name: RouteNames.contests,
        builder: (context, state) => const ContestsScreen(),
      ),
      GoRoute(
        path: '/contests/:id',
        name: RouteNames.contestDetail,
        builder: (context, state) => ContestDetailScreen(contestId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/live-events',
        name: RouteNames.liveEvents,
        builder: (context, state) => const LiveEventsScreen(),
      ),
      GoRoute(
        path: '/live-events/:id',
        name: RouteNames.liveEventDetail,
        builder: (context, state) => LiveEventDetailScreen(eventId: state.pathParameters['id']!),
      ),
      // Batch 2 learner reads (§9.5) — appended only; no existing route altered.
      // `/profiles/compare` is a static sibling of `:username` and is declared
      // first so the literal segment wins during matching.
      GoRoute(
        path: '/profiles/compare',
        name: 'profile-compare',
        builder: (context, state) => ProfileCompareScreen(
          username: state.uri.queryParameters['username'] ?? '',
        ),
      ),
      GoRoute(
        path: '/profiles/:username',
        name: 'public-profile',
        builder: (context, state) => PublicProfileScreen(
          username: state.pathParameters['username'] ?? '',
        ),
      ),
      GoRoute(
        path: '/social/impact-leaders',
        name: 'social-impact-leaders',
        builder: (context, state) => const ImpactLeadersScreen(),
      ),
      GoRoute(
        path: '/reward-center',
        name: 'reward-center',
        builder: (context, state) => const RewardCenterScreen(),
      ),
      // Final six §9.5 reads — appended only; no existing route altered.
      // Detail routes take their id from the path; the sandbox result reads its
      // required session binding from ?guest_session_id= and is never anonymous.
      GoRoute(
        path: '/quiz/knowledge-atoms/:atom',
        name: 'knowledge-atom-detail',
        builder: (context, state) => KnowledgeAtomDetailScreen(
          atomId: state.pathParameters['atom'] ?? '',
        ),
      ),
      GoRoute(
        path: '/quiz/profile-onboarding/status',
        name: 'profile-onboarding-status',
        builder: (context, state) => const ProfileOnboardingStatusScreen(),
      ),
      GoRoute(
        path: '/quiz/marketplace/products/:product',
        name: 'marketplace-product-detail',
        builder: (context, state) => MarketplaceProductDetailScreen(
          productId: state.pathParameters['product'] ?? '',
        ),
      ),
      GoRoute(
        path: '/quiz/creator/applications/current',
        name: 'creator-application-status',
        builder: (context, state) => const CreatorApplicationStatusScreen(),
      ),
      GoRoute(
        path: '/quiz/battle-rooms/:lobby',
        name: 'battle-room-detail',
        builder: (context, state) => BattleRoomDetailScreen(
          lobbyId: state.pathParameters['lobby'] ?? '',
        ),
      ),
      GoRoute(
        path: '/social/sandbox/attempts/:attempt',
        name: 'sandbox-attempt-results',
        builder: (context, state) => SandboxAttemptResultsScreen(
          attemptId: state.pathParameters['attempt'] ?? '',
          guestSessionId: state.uri.queryParameters['guest_session_id'] ?? '',
        ),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text(AppLocalizations.of(context)!.routeNotFound(state.uri)),
      ),
    ),
  );

  /// Handle an incoming deep link URI (called from Firebase Messaging / uni_links).
  String? handleDeepLink(Uri uri) => DeepLinkHandler.parse(uri);
}
