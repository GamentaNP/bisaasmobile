import 'package:bisaasmobile/core/storage/preferences.dart';
import 'package:bisaasmobile/features/notifications/presentation/screens/notification_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import '../../support/localized_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(tzdata.initializeTimeZones);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reminder_time': '07:30',
      'notification_email': false,
      'notification_telegram': true,
      'notification_whatsapp': false,
    });
    // The singleton persists within a test isolate; init at least once.
    await Preferences.init();
  });

  testWidgets('renders the saved reminder and channel choices', (tester) async {
    await tester.pumpWidget(
      localizedApp(child: const NotificationSettingsScreen()),
    );
    await tester.pump();

    expect(find.text('07:30'), findsOneWidget);
    final switches = tester
        .widgetList<SwitchListTile>(find.byType(SwitchListTile))
        .toList(growable: false);
    expect(switches, hasLength(3));
    expect(switches[0].value, isFalse, reason: 'email');
    expect(switches[1].value, isTrue, reason: 'telegram');
    expect(switches[2].value, isFalse, reason: 'whatsapp');
  });
}
