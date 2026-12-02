library;

import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:intl/intl.dart' show Intl;
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:timezone/data/latest.dart' as tz;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/analytics/crash_reporting.dart';
import '../core/device/system_ui_service.dart';
import '../core/errors/error_reporter.dart';
import '../core/logging/app_logger.dart';
import '../core/network/dio_client.dart';
import '../core/network/response_cache_store.dart';
import '../core/notifications/local_notification_service.dart';
import '../core/notifications/push_notification_service.dart';
import '../core/security/app_security.dart';
import '../core/security/tenant_store.dart';
import '../core/security/token_manager.dart';
import '../core/storage/database/app_database.dart';
import '../core/storage/preferences.dart';

Future<void> bootstrap() async {
  // Initialize Key-Value preferences
  await Preferences.init();

  // Timezone for local notifications.
  tz.initializeTimeZones();

  SystemUiService.setPreferredOrientations();
  await SystemUiService.setTransparentStatusBar();

  // Firebase — guarded (works without google-services.json in dev).
  try {
    await Firebase.initializeApp();
    // Automatic events are not routed through ConsentGatedAnalytics, so
    // collection starts off here and is enabled only by the consent listener.
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(false);
    // Data-only pushes while terminated/backgrounded — top-level handler.
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    CrashReporting.enableInDev();
    await CrashReporting.configure(enabled: !kDebugMode);
    await CrashReporting.setContext({
      'env': const String.fromEnvironment('ENV', defaultValue: 'dev'),
    });
    AppLogger.i('Firebase initialized');
    // Feature flags come from GET /api/v1/app/config (see appConfigProvider), not
    // from Remote Config. Two sources for the same switches let them disagree, and
    // they did: the Firebase copy defaulted economy_enabled to true while the
    // operator's live config said false, so a kill-switch could be ignored.
  } catch (e, st) {
    AppLogger.w(
      'Firebase not configured (dev without google-services.json): $e',
    );
    if (kDebugMode) AppLogger.d(st);
  }

  // Warm Drift DB so the first screen never blocks on schema creation.
  AppDatabase.instance();

  // Local notifications — the daily reminder fires at the user's saved local
  // time (default 08:00), not a hardcoded hour.
  try {
    final local = LocalNotificationService(FlutterLocalNotificationsPlugin());
    await local.init();
    final parts = Preferences.instance.reminderTime.split(':');
    final hour = int.tryParse(parts.first) ?? 8;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    await local.scheduleDailyQuizReminder(hour: hour, minute: minute);
    AppLogger.i('Local notifications ready — daily $hour:$minute scheduled');
  } catch (e) {
    AppLogger.w('Local notifications init failed (likely web): $e');
  }

  final tokens = TokenManager.shared;
  final existing = await tokens.readDeviceName();
  if (existing == null) {
    await TokenManager.resolveDeviceName(tokens);
  }
  // The database is warmed above (line ~55), so the response cache is ready
  // before the first request. Passing it here rather than constructing it
  // inside DioClient keeps the network layer free of a storage dependency and
  // lets tests boot a client with no cache at all.
  await DioClient.init(
    tokens: tokens,
    cache: ResponseCacheStore(AppDatabase.instance()),
    // The organization selection rides the same session and the same Dio
    // chain; passing it explicitly keeps the wiring visible in one place.
    tenants: TenantStore.shared,
  );

  // `GET /app/config` is NOT fetched here.
  //
  // It used to be, awaited, before `runApp` — a 578-byte request standing
  // between the process starting and the first pixel. With a 15s connect
  // timeout (`ApiConfig.connectTimeout`) a bad connection produced a blank
  // screen for a quarter of a minute, and `ResponseCachePolicy` deliberately
  // refuses to cache this path, so the cache could never have covered it.
  //
  // Nothing about the config needs to be pre-frame. `appConfigProvider` fetches
  // it, `applyAppConfig` latches the version floor into the update gate, and
  // both `MaintenanceGate` and `ForceUpdateGate` are widgets that already read
  // it reactively. A stale maintenance switch for one launch is survivable; a
  // blank launch is not. `LoveMcqApp.initState` warms the provider so the
  // request starts on the first frame instead of on first use.

  // Honor the saved locale on the wire (Accept-Language) per AGENTS.md.
  final savedLocale = Preferences.instance.locale;
  if (savedLocale != null) DioClient.instance.setLocale(savedLocale);
  // DateFormat otherwise follows the device locale, not the language the user
  // picked in Settings.
  Intl.defaultLocale =
      savedLocale ??
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;

  // Global error handlers → the central funnel, with correct fatality.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(
      ErrorReporter.reportFatal(
        details.exception,
        details.stack ?? StackTrace.current,
        reason: 'FlutterError',
      ),
    );
  };
  PlatformDispatcher.instance.onError = (e, st) {
    unawaited(
      ErrorReporter.reportFatal(e, st, reason: 'PlatformDispatcher'),
    );
    return true;
  };

  // Sentry only in release builds compiled with a DSN — without init,
  // captureException would silently drop events.
  const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  if (kReleaseMode && sentryDsn.isNotEmpty) {
    await SentryFlutter.init((options) {
      options.dsn = sentryDsn;
      options.tracesSampleRate = 0.2;
    });
    ErrorReporter.sentryEnabled = true;
  }

  // Security audit � freeRASP init then best-effort warn (no brick on false positive).
  await AppSecurity.init();
  await AppSecurity.auditOrWarn();

  // License for flutter_markdown etc. — no extra setup.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
}
