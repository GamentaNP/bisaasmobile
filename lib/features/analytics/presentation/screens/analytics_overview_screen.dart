import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/error_handler.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/contextual_doubt_sheet.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../domain/entities/analytics.dart';
import '../controllers/analytics_controller.dart';

/// Learner analytics from `GET /quiz/analytics/overview`.
///
/// Every figure shown here was computed by the server and scoped to the
/// credential tenant. No accuracy, ranking or grade is recalculated locally.
class AnalyticsOverviewScreen extends ConsumerStatefulWidget {
  const AnalyticsOverviewScreen({super.key});

  @override
  ConsumerState<AnalyticsOverviewScreen> createState() =>
      _AnalyticsOverviewScreenState();
}

class _AnalyticsOverviewScreenState
    extends ConsumerState<AnalyticsOverviewScreen> {
  static const _uuid = Uuid();
  bool _launching = false;

  Future<void> _launchDrill({
    String scopeLevel = 'micro',
    String? questionType,
  }) async {
    if (_launching) return;
    setState(() => _launching = true);
    try {
      final dio = ref.read(dioProvider);
      final res = await dio.post<Map<String, dynamic>>(
        '/quiz/study-planner/verification-attempts',
        data: <String, dynamic>{
          'scope_level': scopeLevel,
          'question_type': ?questionType,
          'question_count': scopeLevel == 'verification' ? 15 : 10,
          'mode': scopeLevel == 'verification' ? 'exam' : 'practice',
        },
        options: Options(
          headers: {'Idempotency-Key': 'analytics-drill-${_uuid.v4()}'},
        ),
      );
      final body = res.data ?? const <String, dynamic>{};
      final data = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : body;
      final attemptId = (data['attempt_id'] as num?)?.toInt();
      if (attemptId != null && mounted) {
        unawaited(context.push('/quiz/attempt/$attemptId'));
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.analyticsStartDrillError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final async = ref.watch(analyticsOverviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.analyticsYourProgress),
        actions: [
          IconButton(
            tooltip: l10n.eiceAskAiCoach,
            onPressed: () => showContextualDoubtSheet(
              context,
              surface: 'weak_area_report',
              questionPreview: 'Analyze my weak subjects, question types, and claimed-vs-verified gaps',
            ),
            icon: const Icon(Icons.auto_awesome_rounded),
          ),
        ],
      ),
      body: async.when(
        data: (overview) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(analyticsOverviewProvider);
            await ref
                .read(analyticsOverviewProvider.future)
                .catchError(
                  (_) => const AnalyticsOverview(
                    userStats: AnalyticsUserStats(),
                    categoryPerformance: [],
                    heatmap: WeakTopicHeatmap(
                      summary: AnalyticsHeatmapSummary(),
                      topics: [],
                    ),
                  ),
                );
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: l10n.quizResultAccuracy,
                      value: l10n.commonPercent(
                        overview.userStats.accuracyPercent,
                      ),
                      icon: Icons.flag_rounded,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatCard(
                      label: l10n.tutorAvgScore,
                      value: '${overview.userStats.averageScore}',
                      icon: Icons.score_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _StatCard(
                label: l10n.analyticsTotalAttempts,
                value: '${overview.userStats.totalAttempts}',
                icon: Icons.replay_rounded,
              ),
              const SizedBox(height: 8),
              _StatCard(
                label: l10n.analyticsQuestionsAnswered,
                value: '${overview.userStats.totalQuestionsAnswered}',
                icon: Icons.question_answer_rounded,
              ),
              const SizedBox(height: 8),
              _StatCard(
                label: l10n.analyticsCorrectAnswers,
                value: '${overview.userStats.correctAnswers}',
                icon: Icons.check_circle_outline_rounded,
              ),
              const SizedBox(height: 16),
              Text(l10n.profileLearning, style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              if (overview.categoryPerformance.isEmpty)
                EmptyState(
                  title: l10n.leaderboardNoEntries,
                  icon: Icons.category_outlined,
                  compact: true,
                )
              else
                for (final category in overview.categoryPerformance)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(category.categoryName),
                      trailing: Text(
                        l10n.commonPercent(category.accuracyPercent),
                        style: TextStyle(color: AppColors.brand),
                      ),
                    ),
                  ),
              const SizedBox(height: 16),
              Text(l10n.practiceWeakTopics, style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              Text(
                l10n.practiceWeakTopicsServerNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              if (overview.heatmap.topics.isEmpty)
                EmptyState(
                  title: l10n.practiceNoWeakTopics,
                  subtitle: l10n.practiceWeakTopicsNeedsAttempts,
                  icon: Icons.bolt_outlined,
                  compact: true,
                )
              else
                for (final topic in overview.heatmap.topics)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(topic.topicName)),
                              Text(
                                l10n.commonPercent(topic.accuracyPercent),
                                style: TextStyle(color: AppColors.brand),
                              ),
                            ],
                          ),
                          if (topic.categoryName != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              topic.categoryName!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              if (overview.betaFreeEnabled) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.correctGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    l10n.analyticsBetaActiveBanner,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              if (overview.claimVsProof != null) ...[
                const SizedBox(height: 16),
                Text(
                  l10n.analyticsClaimVsProofTitle,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.analyticsClaimVsProofSummary(
                            overview.claimVsProof!.claimedAvgPercent
                                .toStringAsFixed(0),
                            overview.claimVsProof!.verifiedAvgPercent
                                .toStringAsFixed(0),
                            overview.claimVsProof!.bluffGapPercent
                                .toStringAsFixed(0),
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.tonalIcon(
                          onPressed: _launching
                              ? null
                              : () => _launchDrill(scopeLevel: 'verification'),
                          icon: const Icon(Icons.verified_outlined, size: 16),
                          label: Text(
                            _launching
                                ? l10n.commonStarting
                                : l10n.analyticsVerifyClaimedTopics,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (overview.questionTypePerformance.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  l10n.analyticsQuestionFormatsTitle,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                for (final qt in overview.questionTypePerformance)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(qt.label ?? qt.questionType),
                      subtitle: Text(
                        l10n.analyticsFormatStats(
                          qt.correctAnswers,
                          qt.totalAnswered,
                          qt.band,
                          qt.averageTimeSeconds != null
                              ? ' · ${qt.averageTimeSeconds}s avg'
                              : '',
                        ),
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: _launching
                            ? null
                            : () => _launchDrill(
                                scopeLevel: 'micro',
                                questionType: qt.questionType,
                              ),
                        child: Text(
                          l10n.analyticsDrillCta(
                            qt.accuracyPercent.toStringAsFixed(0),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => showContextualDoubtSheet(
                  context,
                  surface: 'weak_area_report',
                  questionPreview: 'Analyze my weak subjects, question types, and claimed-vs-verified gaps',
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: Text(l10n.analyticsAskCoachWeaknesses),
              ),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ErrorView(
              message: ErrorHandler.handle(e).message,
              onRetry: () => ref.invalidate(analyticsOverviewProvider),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: AppColors.xpGold, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: theme.textTheme.titleMedium),
                  Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
