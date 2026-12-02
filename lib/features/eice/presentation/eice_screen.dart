import '../../../l10n/app_localizations.dart';
import '../../../app/localization/l10n.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/contextual_doubt_sheet.dart';
import '../../courses/data/providers/courses_providers.dart';
import '../../courses/domain/entities/course_catalog.dart';
import '../data/providers/eice_providers.dart';
import '../domain/entities/eice_data.dart';
import '../domain/repositories/eice_repository.dart';
import 'widgets/flip_countdown.dart';
import 'widgets/payload_view.dart';
import 'widgets/readiness_card.dart';
import 'widgets/study_plan_calendar.dart';

// Kept at its old location: widget tests override the data source through
// this name, and the repository provider watches the same instance.
export '../data/providers/eice_providers.dart' show eiceRemoteProvider;

/// Prefer the server's own message — it is written for users ("No active
/// target exam found."), whereas `ApiException.toString()` is not.
///
/// Unwraps the `ApiException` out of a `DioException` too, so this is correct
/// whether or not the call went through `AuthInterceptor`.
String friendlyError(Object e) {
  if (e is ApiException) return e.message;
  if (e is DioException) {
    final inner = e.error;
    if (inner is ApiException) return inner.message;
  }
  return appL10n().eiceSectionFailed(e);
}

class EiceScreen extends ConsumerStatefulWidget {
  const EiceScreen({super.key});

  @override
  ConsumerState<EiceScreen> createState() => _EiceScreenState();
}

class _EiceScreenState extends ConsumerState<EiceScreen> {
  int _revision = 0;

  void _reloadAll() {
    if (mounted) setState(() => _revision++);
  }

  Future<void> _openCreateGoalSheet() async {
    final repo = ref.read(eiceRepositoryProvider);
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateGoalSheet(repo: repo),
    );
    if (created == true) {
      _reloadAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final repo = ref.watch(eiceRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.eiceTitle),
        actions: [
          IconButton(
            tooltip: 'Ask AI Coach',
            onPressed: () => showContextualDoubtSheet(
              context,
              surface: 'study_planner',
              questionPreview:
                  'Plan around my work schedule, multi-course load & upcoming exams',
            ),
            icon: const Icon(Icons.auto_awesome_rounded),
          ),
          IconButton(
            tooltip: 'Add Exam Goal',
            onPressed: _openCreateGoalSheet,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        key: ValueKey('eice-rev-$_revision'),
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.eiceExplain,
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: _openCreateGoalSheet,
                icon: const Icon(Icons.flag_rounded, size: 16),
                label: const Text('New Exam Goal'),
              ),
              OutlinedButton.icon(
                onPressed: () => showContextualDoubtSheet(
                  context,
                  surface: 'study_planner',
                  questionPreview:
                      'Build my schedule around my job hours or launch a verification quiz',
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: const Text('Plan via AI Coach'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Card(
            title: l10n.eiceCoach,
            fetcher: repo.getCoach,
          ),
          StudyPlanCard(
            combinedPlan: repo.getCombinedStudyPlan,
            coach: repo.getCoach,
            studyPlan: repo.getStudyPlan,
            onCreateVerificationAttempt: repo.createVerificationAttempt,
            onUpsertCommitment: repo.upsertCommitment,
            onReloadAll: _reloadAll,
          ),
          ReadinessCard(
            coach: repo.getCoach,
            readiness: repo.getReadiness,
          ),
          // Triage has no exam-less route - it needs the numeric exam id that
          // only the coach response carries, so it waits on that.
          _TriageCard(coach: repo.getCoach, triage: repo.getTriage),
          _CardList(
            title: l10n.eiceSprint,
            fetcher: repo.getSprint,
          ),
          _Card(
            title: l10n.eiceWeeklyReport,
            fetcher: repo.getWeekly,
          ),
        ],
      ),
    );
  }
}

class _Card extends StatefulWidget {
  const _Card({required this.title, required this.fetcher});
  final String title;
  final Future<EicePayload?> Function() fetcher;

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  EicePayload? data;
  bool loading = false;
  String? err;

  Future<void> _load() async {
    setState(() {
      loading = true;
      err = null;
    });
    try {
      final res = await widget.fetcher();
      if (!mounted) return;
      setState(() {
        data = res;
        loading = false;
        // The data source now propagates failures rather than returning null,
        // so a null here means the server genuinely sent no payload.
        if (res == null) err = 'Nothing to show for this section yet.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        data = null;
        loading = false;
        err = friendlyError(e);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (loading) const LinearProgressIndicator(),
            if (err != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    err!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(l10n.retry),
                  ),
                ],
              ),
            if (!loading && err == null && data != null)
              PayloadView(data: data?.raw),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: loading ? null : _load,
                child: Text(l10n.streakRefresh),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardList extends StatefulWidget {
  const _CardList({required this.title, required this.fetcher});
  final String title;
  final Future<List<EicePayload>> Function() fetcher;

  @override
  State<_CardList> createState() => _CardListState();
}

class _CardListState extends State<_CardList> {
  List<EicePayload> items = [];
  bool loading = false;
  String? err;

  Future<void> _load() async {
    setState(() {
      loading = true;
      err = null;
    });
    try {
      final res = await widget.fetcher();
      if (!mounted) return;
      setState(() {
        items = res;
        loading = false;
        if (res.isEmpty) err = 'No items in your recall queue yet.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        items = [];
        loading = false;
        err = friendlyError(e);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (loading) const LinearProgressIndicator(),
            if (err != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    err!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(l10n.retry),
                  ),
                ],
              ),
            if (err == null && !loading && items.isNotEmpty)
              PayloadView(data: items.map((e) => e.raw).toList()),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: loading ? null : _load,
                child: Text(l10n.streakRefresh),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
/// Triage needs a numeric exam id, which only the coach response provides, so
/// this card resolves the id first. The coach call is cheap and idempotent, and
/// it keeps the id derivation in one place instead of guessing one.
class _TriageCard extends StatefulWidget {
  const _TriageCard({required this.coach, required this.triage});
  final Future<EicePayload?> Function() coach;
  final Future<EicePayload?> Function(int examId) triage;

  @override
  State<_TriageCard> createState() => _TriageCardState();
}

class _TriageCardState extends State<_TriageCard> {
  EicePayload? data;
  bool loading = false;
  String? err;

  Future<void> _load() async {
    setState(() {
      loading = true;
      err = null;
    });
    try {
      final coach = await widget.coach();
      final examId = _examIdOf(coach);
      if (examId == null) {
        if (!mounted) return;
        setState(() {
          data = null;
          loading = false;
          err = coach == null
              ? 'Nothing to show for this section yet.'
              : 'No target exam set up yet, so there is nothing to triage.';
        });
        return;
      }
      final res = await widget.triage(examId);
      if (!mounted) return;
      setState(() {
        data = res;
        loading = false;
        if (res == null) err = 'Nothing to show for this section yet.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        data = null;
        loading = false;
        err = friendlyError(e);
      });
    }
  }

  /// `exam_id` is the server's own field on the coach payload; reading it is
  /// now the entity's job rather than an ad-hoc map lookup in the widget.
  static int? _examIdOf(EicePayload? coach) => coach?.examId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.eiceTriage,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (loading) const LinearProgressIndicator(),
            if (err != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    err!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(l10n.retry),
                  ),
                ],
              ),
            if (!loading && err == null && data != null)
              PayloadView(data: data?.raw),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: loading ? null : _load,
                child: Text(l10n.streakRefresh),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// This card prefers the server-merged all-courses plan. If that endpoint is
/// unavailable it falls back to the single-exam plan, resolving the numeric
/// exam id from the coach response the same way `_TriageCard` does. Unlike the
/// other cards it never renders the raw payload: the plan has its own
/// day-by-day presentation and its own countdown.
class StudyPlanCard extends StatefulWidget {
  const StudyPlanCard({
    super.key,
    required this.combinedPlan,
    required this.coach,
    required this.studyPlan,
    this.onCreateVerificationAttempt,
    this.onUpsertCommitment,
    this.onReloadAll,
  });

  /// All enrolled courses in one server-merged plan.
  final Future<EicePayload?> Function() combinedPlan;
  final Future<EicePayload?> Function() coach;
  final Future<EicePayload?> Function(int examId) studyPlan;
  final Future<EicePayload?> Function(Map<String, dynamic>, {String? idempotencyKey})? onCreateVerificationAttempt;
  final Future<EicePayload?> Function(Map<String, dynamic>, {String? idempotencyKey})? onUpsertCommitment;
  final VoidCallback? onReloadAll;

  @override
  State<StudyPlanCard> createState() => _StudyPlanCardState();
}

class _StudyPlanCardState extends State<StudyPlanCard> {
  static const _uuid = Uuid();
  EicePayload? data;
  bool loading = false;
  bool busyAction = false;
  String? err;

  Future<void> _load() async {
    // `appL10n()` is safe after an await; `BuildContext` is not.
    final l10n = appL10n();
    setState(() {
      loading = true;
      err = null;
    });
    try {
      // Prefer the server's merged plan: a student can be enrolled in several
      // courses, and one combined timetable is the only view that cannot
      // double-book a day. A null payload is a real "no plan" answer; a
      // transport failure falls through to the single-exam endpoint so an
      // older backend cannot leave the card permanently broken.
      EicePayload? combined;
      try {
        combined = await widget.combinedPlan();
      } catch (_) {
        combined = null;
      }
      if (combined != null) {
        if (!mounted) return;
        setState(() {
          data = combined;
          loading = false;
        });
        return;
      }

      final coach = await widget.coach();
      final examId = coach?.examId;
      if (examId == null) {
        if (!mounted) return;
        setState(() {
          data = null;
          loading = false;
          err = '${l10n.eiceNoData} ${l10n.onboardingTargetExamBody}';
        });
        return;
      }
      final res = await widget.studyPlan(examId);
      if (!mounted) return;
      setState(() {
        data = res;
        loading = false;
        // The data source throws on a transport or contract failure, so a null
        // here means the server really published no plan.
        if (res == null) err = l10n.eiceNoData;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        data = null;
        loading = false;
        err = friendlyError(e);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.eiceStudyPlan,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (loading) const LinearProgressIndicator(),
            if (err != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    err!,
                    style: TextStyle(fontSize: 12, color: colorScheme.error),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(l10n.retry),
                  ),
                ],
              ),
            if (!loading && err == null && data != null) ...[
              if (data!.examName != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    data!.examName!,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              FlipCountdown(
                targetDate: data!.targetDate,
                daysRemaining: data!.daysRemaining,
                timezoneLabel: data!.timezoneLabel,
              ),
              const SizedBox(height: 12),
              StudyPlanCalendar(payload: data!),
              if (data!.isBetaFreeEnabled ||
                  data!.competitionTarget != null ||
                  data!.perExamBudget.isNotEmpty ||
                  data!.scientificSchedule.isNotEmpty ||
                  data!.upcomingAlerts.isNotEmpty ||
                  data!.commitments.isNotEmpty) ...[
                const SizedBox(height: 14),
                _EnhancedPlannerPanels(
                  payload: data!,
                  busyAction: busyAction,
                  onVerifyExam: (examId) => _launchVerification(examId: examId),
                  onLockCommitment: (examId) => _lockCommitment(examId: examId),
                ),
              ],
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: loading ? null : _load,
                child: Text(l10n.streakRefresh),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _launchVerification({int? examId}) async {
    final creator = widget.onCreateVerificationAttempt;
    if (creator == null || busyAction) return;
    setState(() => busyAction = true);
    try {
      final res = await creator(
        <String, dynamic>{
          'exam_id': ?examId,
          'scope_level': 'verification',
          'mode': 'exam',
        },
        idempotencyKey: 'eice-verify-${examId ?? 0}-${_uuid.v4()}',
      );
      final attemptId = (res?.raw['attempt_id'] as num?)?.toInt();
      if (attemptId != null && mounted) {
        unawaited(context.push('/quiz/attempt/$attemptId'));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => busyAction = false);
    }
  }

  Future<void> _lockCommitment({int? examId}) async {
    final upsert = widget.onUpsertCommitment;
    if (upsert == null || busyAction) return;
    setState(() => busyAction = true);
    try {
      await upsert(
        <String, dynamic>{
          'quiz_target_exam_id': ?examId,
          'target_local_time': '21:30',
          'required_questions': 35,
          'required_minutes': 90,
        },
        idempotencyKey: 'eice-commit-${examId ?? 0}-${_uuid.v4()}',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Today's local study contract locked!")),
        );
      }
      widget.onReloadAll?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => busyAction = false);
    }
  }
}

class _EnhancedPlannerPanels extends StatelessWidget {
  const _EnhancedPlannerPanels({
    required this.payload,
    required this.busyAction,
    required this.onVerifyExam,
    required this.onLockCommitment,
  });

  final EicePayload payload;
  final bool busyAction;
  final Future<void> Function(int? examId) onVerifyExam;
  final Future<void> Function(int? examId) onLockCommitment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comp = payload.competitionTarget;
    final budgets = payload.perExamBudget;
    final windows = payload.scientificSchedule;
    final alerts = payload.upcomingAlerts;
    final commits = payload.commitments;
    final diag = payload.diagnostics;
    final claimRaw = diag?['claim_vs_proof'];
    final claimGap = claimRaw is Map<String, dynamic>
        ? (claimRaw['bluff_gap_percent'] as num?)?.toDouble()
        : null;
    final primaryExamId = payload.examId ??
        (payload.examSummaries.isNotEmpty
            ? (payload.examSummaries.first['id'] as num?)?.toInt()
            : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (payload.isBetaFreeEnabled)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.correctGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_rounded, size: 15, color: AppColors.correctGreen),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Free Beta Access active — full AI coaching, verification & multi-course tools unlocked.',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        if (comp != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  comp['tier_label']?.toString() ?? 'Competition Target & Training Load',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Posts: ${comp['vacant_posts'] ?? '—'} · Applicants: ${comp['estimated_applicants'] ?? '—'} · Target Accuracy: ${comp['recommended_accuracy_target'] ?? '—'}%',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        if (budgets.isNotEmpty) ...[
          const Text(
            'Multi-Course Daily Split',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final b in budgets)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${b['exam_name'] ?? b['course_name'] ?? 'Track'}: ${b['allocated_questions'] ?? 0} Qs · ${b['allocated_minutes'] ?? 0}m',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (windows.isNotEmpty) ...[
          const Text(
            'Scientific Study Windows (Local Time)',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          for (final w in windows.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.schedule_rounded, size: 15, color: AppColors.brand),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${w['window_local'] ?? ''} · ${w['label'] ?? 'Study block'} (${w['minutes'] ?? 0}m · ${w['questions'] ?? 0} Qs)',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (alerts.isNotEmpty) ...[
          for (final a in alerts.take(3))
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.xpGold.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_rounded, size: 15, color: AppColors.goldShadow),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${a['title'] ?? a['type'] ?? 'Reminder'} (${a['trigger_local'] ?? ''}): ${a['body'] ?? a['message'] ?? ''}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (commits.isNotEmpty || claimGap != null) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: (claimGap != null && claimGap >= 15)
                    ? AppColors.wrongRed.withValues(alpha: 0.45)
                    : AppColors.brand.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  claimGap != null && claimGap >= 15
                      ? 'Teacher Audit: Claim vs Proof Gap ${claimGap.toStringAsFixed(0)}%'
                      : 'Daily Contract & Claim Verification',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: (claimGap != null && claimGap >= 15)
                        ? AppColors.wrongRed
                        : AppColors.brand,
                  ),
                ),
                for (final c in commits.take(2))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${c['local_date'] ?? ''} · Due ${c['target_local_time'] ?? ''} · ${c['questions_completed'] ?? 0}/${c['required_questions'] ?? 0} Qs (${c['status'] ?? 'pending'})',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: busyAction ? null : () => onVerifyExam(primaryExamId),
              icon: const Icon(Icons.verified_user_rounded, size: 16),
              label: Text(busyAction ? 'Starting...' : 'Verify Claim Quiz'),
            ),
            OutlinedButton.icon(
              onPressed: busyAction ? null : () => onLockCommitment(primaryExamId),
              icon: const Icon(Icons.lock_clock_rounded, size: 16),
              label: const Text("Lock Today's Target"),
            ),
          ],
        ),
      ],
    );
  }
}

class _CreateGoalSheet extends ConsumerStatefulWidget {
  const _CreateGoalSheet({required this.repo});
  final EiceRepository repo;

  @override
  ConsumerState<_CreateGoalSheet> createState() => _CreateGoalSheetState();
}

class _CreateGoalSheetState extends ConsumerState<_CreateGoalSheet> {
  static const _uuid = Uuid();
  final _nameCtrl = TextEditingController(text: 'Civil Engineering Goal');
  final _dateCtrl = TextEditingController(
    text: DateTime.now()
        .add(const Duration(days: 90))
        .toIso8601String()
        .split('T')
        .first,
  );
  final _postsCtrl = TextEditingController(text: '50');
  final _applicantsCtrl = TextEditingController(text: '10000');
  final _minutesCtrl = TextEditingController(text: '120');
  final _questionsCtrl = TextEditingController(text: '45');
  final _shiftStartCtrl = TextEditingController(text: '09:00');
  final _shiftEndCtrl = TextEditingController(text: '17:00');
  int? _selectedCourseId;
  String _employmentStatus = 'working';
  String _chronotype = 'morning';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dateCtrl.dispose();
    _postsCtrl.dispose();
    _applicantsCtrl.dispose();
    _minutesCtrl.dispose();
    _questionsCtrl.dispose();
    _shiftStartCtrl.dispose();
    _shiftEndCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(List<CourseCatalogEntry> courses) async {
    if (_saving) return;
    final courseId = _selectedCourseId ??
        (courses.isNotEmpty ? int.tryParse(courses.first.id) : null);
    if (courseId == null) {
      setState(() => _error = 'Please wait for course list or select a course first.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repo.createExam(
        <String, dynamic>{
          'exam_name': _nameCtrl.text.trim(),
          'quiz_course_id': courseId,
          'target_date': _dateCtrl.text.trim(),
          'daily_question_goal': (int.tryParse(_questionsCtrl.text) ?? 45).clamp(1, 500),
          'daily_minutes': (int.tryParse(_minutesCtrl.text) ?? 120).clamp(10, 720),
          'vacant_posts': int.tryParse(_postsCtrl.text),
          'estimated_applicants': int.tryParse(_applicantsCtrl.text),
          'work_schedule': <String, dynamic>{
            'employment_status': _employmentStatus,
            if (_employmentStatus != 'student') ...{
              'shift_start': _shiftStartCtrl.text.trim(),
              'shift_end': _shiftEndCtrl.text.trim(),
            },
            'daily_cutoff_time': '21:30',
            'chronotype': _chronotype,
            'alerts_enabled': true,
          },
        },
        idempotencyKey: 'create-exam-${_uuid.v4()}',
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final courses = ref.watch(coursesProvider).value ?? const <CourseCatalogEntry>[];
    final effectiveCourseId = _selectedCourseId ??
        (courses.isNotEmpty ? int.tryParse(courses.first.id) : null);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + inset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Set Exam Goal & Work Routine',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (courses.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                initialValue: effectiveCourseId,
                decoration: const InputDecoration(
                  labelText: 'Course / Track',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  for (final c in courses)
                    if (int.tryParse(c.id) != null)
                      DropdownMenuItem<int>(
                        value: int.parse(c.id),
                        child: Text(c.title, overflow: TextOverflow.ellipsis),
                      ),
                ],
                onChanged: (v) => setState(() => _selectedCourseId = v),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Target Exam Name',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dateCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Exam Date (YYYY-MM-DD)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _minutesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Daily Minutes',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _questionsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Daily Qs',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _postsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Vacant Posts (e.g. 50)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _applicantsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Applicants (e.g. 10000)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _employmentStatus,
              decoration: const InputDecoration(
                labelText: 'Job / Study Routine',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: 'student', child: Text('Full-time Student')),
                DropdownMenuItem(value: 'working', child: Text('Working Professional')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _employmentStatus = v);
              },
            ),
            if (_employmentStatus != 'student') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _shiftStartCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Job Start (HH:MM)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _shiftEndCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Job End (HH:MM)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _chronotype,
              decoration: const InputDecoration(
                labelText: 'Peak Biological Focus',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: 'morning', child: Text('Early Bird (Morning Peak)')),
                DropdownMenuItem(value: 'night', child: Text('Night Owl (Late Peak)')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _chronotype = v);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppColors.wrongRed, fontSize: 12)),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : () => _submit(courses),
                child: Text(_saving ? 'Saving Goal...' : 'Save Goal & Build Schedule'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
