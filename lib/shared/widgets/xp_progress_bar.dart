import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// XP progress bar — server-authoritative, never computes level locally.
///
/// Level/XP comes from `GET /me` or `DashboardDto`; this widget only visualizes.
///
/// [nextLevelXp] is nullable on purpose: the server does not always publish a
/// level threshold. When it is null the widget shows the level and current XP
/// and omits the progress bar entirely, rather than dividing by a made-up
/// total (the previous version hardcoded 1000 here and 100 in the home
/// fallback, so the two screens disagreed).
class XpProgressBar extends StatelessWidget {
  const XpProgressBar({
    required this.level,
    required this.currentXp,
    required this.nextLevelXp,
    super.key,
  });

  final int level;
  final int currentXp;
  final int? nextLevelXp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final threshold = nextLevelXp;
    final hasThreshold = threshold != null && threshold > 0;
    final progress = hasThreshold
        ? (currentXp / threshold).clamp(0.0, 1.0)
        : 0.0;
    final remaining = hasThreshold
        ? (threshold - currentXp).clamp(0, threshold)
        : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.xpGold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  l10n.xpLevelLabel(level),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.xpGold,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hasThreshold
                      ? l10n.xpProgress(currentXp, threshold)
                      : l10n.xpTotal(currentXp),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
              if (remaining != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      size: 14,
                      color: AppColors.xpGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.xpToNext(remaining),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.xpGold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (hasThreshold) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: AppColors.xpGold,
                minHeight: 8,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Minimal coin chip — server wallet only.
class CoinChip extends StatelessWidget {
  const CoinChip({required this.coins, super.key});
  final int coins;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.coinYellow.withValues(alpha: 0.15),
        border: Border.all(color: AppColors.coinYellow.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.monetization_on_rounded,
            size: 18,
            color: AppColors.coinYellow,
          ),
          const SizedBox(width: 6),
          Text(
            '$coins',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.coinYellow,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

/// Streak fire indicator — from `GET /quiz/streak`.
class StreakFire extends StatelessWidget {
  const StreakFire({required this.days, this.compact = false, super.key});
  final int days;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (days <= 0) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.streakOrange.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.streakOrange.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            size: 16,
            color: AppColors.streakOrange,
          ),
          const SizedBox(width: 4),
          Text(
            l10n.xpDayStreak(days),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.streakOrange,
              fontSize: compact ? 11 : 13,
            ),
          ),
        ],
      ),
    );
  }
}
