import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/localization/l10n.dart';
import '../../../../app/providers.dart';
import '../../../../core/notifications/local_notification_service.dart';
import '../../../../core/storage/preferences.dart';
import '../../../../l10n/app_localizations.dart';

/// Reminder time, timezone and channel preferences.
///
/// The server stores `reminder_time` + `timezone` via
/// `PATCH /api/v1/me/notification-preferences`, and the local notification is
/// rescheduled immediately so the device and the record agree.
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  late TimeOfDay _time;
  late bool _email;
  late bool _telegram;
  late bool _whatsapp;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final parts = Preferences.instance.reminderTime.split(':');
    _time = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 8,
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    _email = Preferences.instance.notificationEmail;
    _telegram = Preferences.instance.notificationTelegram;
    _whatsapp = Preferences.instance.notificationWhatsapp;
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: AppLocalizations.of(context)!.notificationReminderTime,
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _saving = true);
    final time =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    final prefs = Preferences.instance;
    await prefs.setReminderTime(time);
    await prefs.setNotificationEmail(_email);
    await prefs.setNotificationTelegram(_telegram);
    await prefs.setNotificationWhatsapp(_whatsapp);

    try {
      // Reschedule locally first so the device honours the choice even if the
      // server call fails.
      final local = LocalNotificationService(FlutterLocalNotificationsPlugin());
      await local.init();
      await local.scheduleDailyQuizReminder(
        hour: _time.hour,
        minute: _time.minute,
      );

      final channel = _email
          ? 'email'
          : (_telegram ? 'telegram' : (_whatsapp ? 'whatsapp' : 'email'));
      await ref.read(dioProvider).patch<dynamic>(
        '/me/notification-preferences',
        data: <String, dynamic>{
          'reminder_time': time,
          'timezone': tz.local.name,
          'preferred_channel': channel,
          'email_enabled': _email,
          'telegram_enabled': _telegram,
          'whatsapp_enabled': _whatsapp,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notificationSaved)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notificationSaveFailed)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n();
    final timeLabel =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsNotificationsSection)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          ListTile(
            leading: const Icon(Icons.schedule_rounded),
            title: Text(l10n.notificationReminderTime),
            subtitle: Text(timeLabel),
            trailing: const Icon(Icons.arrow_drop_down_rounded),
            onTap: _pickTime,
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.public_rounded),
            title: Text(l10n.notificationTimeZone),
            subtitle: Text(tz.local.name),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            secondary: const Icon(Icons.email_outlined),
            title: Text(l10n.notificationEmail),
            value: _email,
            onChanged: (v) => setState(() => _email = v),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            secondary: const Icon(Icons.send_rounded),
            title: Text(l10n.notificationTelegram),
            value: _telegram,
            onChanged: (v) => setState(() => _telegram = v),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            secondary: const Icon(Icons.chat_rounded),
            title: Text(l10n.notificationWhatsapp),
            value: _whatsapp,
            onChanged: (v) => setState(() => _whatsapp = v),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              l10n.notificationReminderHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.notificationSave),
          ),
        ],
      ),
    );
  }
}
