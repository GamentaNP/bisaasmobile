/// Settings — app language, biometric app lock, and session logout.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';

import '../../../../app/feature_bridges.dart';
import '../../../../app/localization/app_languages.dart';
import '../../../../app/localization/locale_controller.dart';
import '../../../../app/providers.dart';
import '../../../../app/theme/appearance_controller.dart';
import '../../../../app/theme/script_fonts.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/security/biometric_auth.dart';
import '../../../../core/storage/preferences.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../app/localization/l10n.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _deleting = false;

  Future<void> _logout() async {
    // AuthRepositoryImpl.logout clears the token (best-effort server call);
    // the app-shell auth listener unregisters the FCM device token.
    try {
      await ref.read(signOutActionProvider)();
    } catch (e) {
      AppLogger.w('Logout failed: $e');
    }
    if (!mounted) return;
    context.go('/login');
  }

  /// Store-policy account deletion: `DELETE /api/v1/account` (server-side
  /// erasure, local session cleared by the repository). Confirmation requires
  /// typing DELETE to prevent accidental taps.
  Future<void> _deleteAccount() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => const _DeleteAccountDialog(),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(deleteAccountActionProvider)();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.statusCode == 403
                ? l10n.settingsSubscriptionActive
                : l10n.settingsDeleteFailed,
          ),
        ),
      );
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsDeleteFailed)),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _deleting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.settingsAccountDeleted)),
    );
    context.go('/login');
  }

  Future<void> _toggleAppLock(bool value) async {
    final l10n = AppLocalizations.of(context)!;
    if (value) {
      final can = await BiometricAuth(LocalAuthentication()).canCheck;
      if (!can) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.settingsNoBiometrics),
          ),
        );
        return;
      }
    }
    await ref.read(appLockProvider).setEnabled(value);
    if (mounted) setState(() {});
  }

  Future<void> _pickLocale(Locale? current) async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showModalBottomSheet<Locale?>(
      context: context,
      showDragHandle: true,
      // The sheet is scrollable and height-capped because the registry is
      // server-driven: adding a language worldwide must not turn the picker into
      // an overflow. A Column sized to its children overflowed the sheet by 308px
      // on a 1440px-tall device, which is why this is not cosmetic.
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: _pickerRows(context, current),
          ),
        ),
      ),
    );
      if (selected == null && current == null) return;
      await ref.read(localeProvider.notifier).setLocale(selected);
      // Persist server-side too. `PATCH /me/locale` exists and validates
      // against config('app.supported_locales'); without this the preference
      // lived only in local prefs, so it was lost on reinstall and invisible to
      // anything server-side. Best-effort: a failed sync must not undo the
      // local choice the user just made.
      final code = selected?.languageCode;
      if (code != null) {
        try {
          await ref.read(syncLocaleActionProvider)(code);
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.settingsLanguageLocalOnly),
            ),
          );
        }
      }
    }

  Future<void> _pickAppearance(ThemeMode current) async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mode in const [
              ThemeMode.light,
              ThemeMode.dark,
              ThemeMode.system,
            ])
              ListTile(
                title: Text(_appearanceLabel(mode)),
                trailing: current == mode
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop<ThemeMode>(mode),
              ),
          ],
        ),
      ),
    );
    if (selected == null) return;
    await ref.read(appearanceProvider.notifier).set(selected);
    // Persist server-side too, so the web and this device agree. Best-effort:
    // a failed sync must not undo the theme the user just picked.
    try {
      await ref.read(syncAppearanceActionProvider)(
        AppearanceController.encode(selected),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsAppearanceLocalOnly)),
      );
    }
  }

  String _appearanceLabel(ThemeMode mode) {
    final l10n = appL10n();
    return switch (mode) {
      ThemeMode.light => l10n.settingsLight,
      ThemeMode.dark => l10n.settingsDark,
      ThemeMode.system => l10n.settingsSystemDefault,
    };
  }

  /// Language names come from the registry in their own script, so a user who
  /// cannot read English can still find their language. The previous list was
  /// four hardcoded strings (and two of those labels were mojibake in source).
  static List<Widget> _pickerRows(BuildContext context, Locale? current) {
    final l10n = AppLocalizations.of(context)!;
    return [
      ListTile(
        title: Text(l10n.settingsSystemDefault),
        trailing: current == null ? const Icon(Icons.check_rounded) : null,
        onTap: () => Navigator.of(context).pop<Locale?>(null),
      ),
      for (final lang in AppLanguages.all)
        ListTile(
          title: Text(
            lang.displayLabel,
            // The label is being read in that language, so it has to render in
            // that language's font. Resolving from the text rather than the
            // active locale is what makes a language nobody enumerated work.
            style: ScriptFonts.forText(
              Theme.of(context).textTheme.bodyLarge!,
              lang.displayLabel,
            ),
          ),
          trailing: current?.languageCode == lang.code
              ? const Icon(Icons.check_rounded)
              : null,
          onTap: () => Navigator.of(context).pop<Locale?>(Locale(lang.code)),
        ),
    ];
  }

  String _localeLabel(Locale? locale) {
    if (locale == null) return appL10n().settingsSystemDefault;
    final lang = AppLanguages.byCode(locale.languageCode);
    if (lang == null) return locale.languageCode;
    return lang.displayLabel;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = ref.watch(localeProvider);
    final appearance = ref.watch(appearanceProvider);
    final lock = ref.watch(appLockProvider);
    // Hidden, not disabled, when this build has no truthful list: a control
    // that is guaranteed to have nothing to switch is worse than no control.
    final organization = ref.watch(organizationSwitcherStateProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      // Inset the tiles so they read as cards instead of edge-to-edge rows.
      // The old full-width `Divider(height: 1)` sat flush against the tile
      // border, which looked like an attached line rather than separation.
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _SectionHeader(l10n.settingsAppearanceSection),
          ListTile(
            leading: const Icon(Icons.brightness_6_rounded),
            title: Text(l10n.settingsAppearance),
            subtitle: Text(_appearanceLabel(appearance)),
            trailing: const Icon(Icons.arrow_drop_down_rounded),
            onTap: () => unawaited(_pickAppearance(appearance)),
          ),
          const SizedBox(height: 12),
          _SectionHeader(l10n.settingsLanguageSection),
          ListTile(
            leading: const Icon(Icons.language_rounded),
            title: Text(l10n.settingsAppLanguage),
            subtitle: Text(_localeLabel(locale)),
            trailing: const Icon(Icons.arrow_drop_down_rounded),
            onTap: () => unawaited(_pickLocale(locale)),
          ),
          const SizedBox(height: 12),
          _SectionHeader(l10n.settingsNotificationsSection),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: Text(l10n.notificationReminderTime),
            subtitle: Text(Preferences.instance.reminderTime),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            onTap: () => context.push('/settings/notifications'),
          ),
          const SizedBox(height: 12),
          _SectionHeader(l10n.settingsSecuritySection),
          SwitchListTile(
            secondary: const Icon(Icons.fingerprint_rounded),
            title: Text(l10n.settingsBiometricLock),
            subtitle: Text(l10n.settingsBiometricLockSub),
            value: lock.enabled,
            onChanged: (v) => unawaited(_toggleAppLock(v)),
          ),
          const SizedBox(height: 12),
          _SectionHeader(l10n.privacyMenu),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.consentTitle),
            subtitle: Text(l10n.settingsPrivacySub),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            onTap: () => context.push('/privacy'),
          ),
          const SizedBox(height: 12),
          _SectionHeader(l10n.settingsAiSection),
          ListTile(
            leading: const Icon(Icons.insights_rounded),
            title: Text(l10n.aiUsageTitle),
            subtitle: Text(l10n.settingsAiUsageSub),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            onTap: () => context.push('/ai/usage'),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.key_rounded),
            title: Text(l10n.aiKeysTitle),
            subtitle: Text(l10n.settingsAiKeysSub),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            onTap: () => context.push('/ai/keys'),
          ),
          if (organization.available) ...[
            const SizedBox(height: 12),
            _SectionHeader(l10n.organization),
            ListTile(
              leading: const Icon(Icons.business_outlined),
              title: Text(l10n.organizationSwitchTitle),
              subtitle: Text(
                organization.selectedName ?? l10n.organizationNone,
              ),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: () => context.push('/settings/organization'),
            ),
          ],
          const SizedBox(height: 12),
          _SectionHeader(l10n.settingsAccountSection),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: Text(l10n.settingsLogOut),
            onTap: () => unawaited(_logout()),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: _deleting
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: Padding(
                      padding: EdgeInsets.all(2),
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  )
                : const Icon(Icons.delete_forever_rounded,
                    color: Colors.redAccent),
            title: Text(l10n.settingsDeleteAccount),
            subtitle: Text(
              l10n.settingsDeleteAccountSub,
            ),
            enabled: !_deleting,
            onTap: () => unawaited(_deleteAccount()),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Type-to-confirm dialog for irreversible account deletion.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final canConfirm = _controller.text.trim().toUpperCase() == 'DELETE';
    return AlertDialog(
      title: Text(l10n.settingsDeleteAccountTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.settingsDeleteAccountBody,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.settingsTypeDeleteToConfirm,
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
          onPressed: canConfirm ? () => Navigator.of(context).pop(true) : null,
          child: Text(l10n.settingsDeleteConfirm),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
