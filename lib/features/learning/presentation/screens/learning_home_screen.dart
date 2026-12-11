// ignore_for_file: avoid_dynamic_calls, body_might_complete_normally_catch_error

import '../../../../l10n/app_localizations.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../controllers/learning_controller.dart';

class LearningHomeScreen extends ConsumerWidget {
  const LearningHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final tracksAsync = ref.watch(learningTracksProvider);
    final todayAsync = ref.watch(todayPlanProvider);
    final reviewsAsync = ref.watch(reviewsDueProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.learningTitle)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(learningTracksProvider);
          ref.invalidate(todayPlanProvider);
          ref.invalidate(reviewsDueProvider);
          await ref.read(learningTracksProvider.future).catchError((_) {});
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            todayAsync.when(
              data: (plan) => _TodayCard(plan: plan),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => _ErrorCard(msg: e.toString(), onRetry: () => ref.invalidate(todayPlanProvider)),
            ),
            const SizedBox(height: 16),
            reviewsAsync.when(
              data: (list) => _ReviewsCard(count: list.length, onOpen: () => context.go('/learning/reviews')),
              loading: () => const SizedBox.shrink(),
              // A failed SRS read means the learner does not know whether they
              // have reviews due. Say so instead of silently hiding the card.
              error: (e, _) => _InlineNotice(
                message: l10n.learningReviewsCountFailed,
                onRetry: () => ref.invalidate(reviewsDueProvider),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.learningTracks, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            tracksAsync.when(
              data: (tracks) => tracks.isEmpty
                  ? Text(l10n.learningNoTracks, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12))
                  : Column(
                      children: tracks
                          .map((t) => Card(
                                child: ListTile(
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(color: AppColors.brand.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                                    child: const Icon(Icons.school_rounded, color: AppColors.brand, size: 18),
                                  ),
                                  title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                  subtitle: t.description != null ? Text(t.description!, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)) : null,
                                   trailing: const Icon(Icons.chevron_right_rounded),
                                   onTap: () => context.go('/learning/tracks'),
                                ),
                              ))
                          .toList(),
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => _ErrorCard(msg: e.toString(), onRetry: () => ref.invalidate(learningTracksProvider)),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => context.go('/tutor/chat'),
              icon: const Icon(Icons.smart_toy_rounded),
              label: Text(l10n.learningAskAiTutor),
            ),
            const SizedBox(height: 8),
            Text(l10n.learningStreamingNote, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.plan});
  final dynamic plan;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Tolerant: plan may be DailyPlan (new) or TodayPlan (legacy) or null
    if (plan == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.3)),
        ),
        child: Text(l10n.learningNoTasks, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
    }
    var tasks = <String>[];
    var title = l10n.learningToday;
    try {
      // Legacy TodayPlan: has tasks + title
      if (plan.tasks is List) {
        tasks = (plan.tasks as List).cast<String>();
        title = (plan.title as String?) ?? l10n.todayTitle;
      } else if (plan.items is List) {
        // DailyPlan: items are DailyPlanItem with label
        final items = plan.items as List;
        tasks = items.map((e) => (e.label ?? e.toString()).toString()).cast<String>().toList();
        title = l10n.learningPlanLabel('${plan.id}');
      }
    } catch (_) {
      try {
        title = (plan.title as String?) ?? l10n.todayTitle;
      } catch (_) {}
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.learningToday, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (tasks.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...tasks.map((t) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Row(children: [const Icon(Icons.check_circle_outline_rounded, size: 14, color: AppColors.correctGreen), const SizedBox(width: 6), Expanded(child: Text(t, style: const TextStyle(fontSize: 12)))]))),
          ] else
            Text(l10n.learningNoTasks, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _ReviewsCard extends StatelessWidget {
  const _ReviewsCard({required this.count, required this.onOpen});
  final int count;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.xpGold.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.xpGold.withValues(alpha: 0.2))),
      child: Row(
        children: [
          const Icon(Icons.repeat_rounded, color: AppColors.goldShadow),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.learningReviewsDueSrs(count), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.goldShadow))),
          TextButton(onPressed: onOpen, child: Text(l10n.learningReviewAction)),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.msg, required this.onRetry});
  final String msg;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.wrongRed.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [Expanded(child: Text(msg, style: const TextStyle(color: AppColors.wrongRed, fontSize: 12))), TextButton(onPressed: onRetry, child: Text(l10n.retry))]),
    );
  }
}

/// A one-line inline error with a retry, for surfaces that would otherwise
/// vanish on failure and leave the user unsure whether they have work due.
class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warnAmberBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warnAmber.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 16, color: AppColors.warningShadow),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12, color: AppColors.warningShadow),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
