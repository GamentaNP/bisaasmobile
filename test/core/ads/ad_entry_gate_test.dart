/// The admin can switch rewarded ads off without shipping a new build.
///
/// Two server flags are required: the general ad switch and the EconomySettings
/// toggle that actually credits coins. SDK availability is a third, independent
/// gate handled by `adRewardReadyProvider`.
library;

import 'package:bisaasmobile/app/config/app_config.dart';
import 'package:bisaasmobile/app/providers.dart';
import 'package:bisaasmobile/app/ads_providers.dart';
import 'package:bisaasmobile/core/consent/consent_controller.dart';
import 'package:bisaasmobile/core/consent/consent_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Granted extends ConsentController {
  @override
  Future<ConsentState> build() async =>
      const ConsentState(decided: true, marketing: true);
}

class _Refused extends ConsentController {
  @override
  Future<ConsentState> build() async =>
      const ConsentState(decided: true, marketing: false);
}

void main() {
  Future<bool> gated(
    Map<String, bool> features, {
    bool marketing = true,
  }) async {
    final container = ProviderContainer(
      overrides: [
        consentProvider.overrideWith(marketing ? _Granted.new : _Refused.new),
        appConfigValueProvider.overrideWithValue(AppConfig(features: features)),
      ],
    );
    addTearDown(container.dispose);
    await container.read(consentProvider.future);
    return container.read(adEntryEnabledProvider);
  }

  test('both server switches on', () async {
    expect(
      await gated(<String, bool>{
        'ads_enabled': true,
        'ads_rewards_enabled': true,
      }),
      isTrue,
    );
  });

  test('general ads on but coin rewards off', () async {
    expect(
      await gated(<String, bool>{
        'ads_enabled': true,
        'ads_rewards_enabled': false,
      }),
      isFalse,
    );
  });

  test('coin rewards on but general ads off', () async {
    expect(
      await gated(<String, bool>{
        'ads_enabled': false,
        'ads_rewards_enabled': true,
      }),
      isFalse,
    );
  });

  test('marketing consent is required', () async {
    expect(
      await gated(
        <String, bool>{'ads_enabled': true, 'ads_rewards_enabled': true},
        marketing: false,
      ),
      isFalse,
    );
  });

  test('no config yet means no ads', () async {
    final container = ProviderContainer(
      overrides: [
        consentProvider.overrideWith(_Granted.new),
        appConfigValueProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    await container.read(consentProvider.future);
    expect(container.read(adEntryEnabledProvider), isFalse);
  });
}
