import '../../../l10n/app_localizations.dart';
import '../../../app/localization/l10n.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/feature_bridges.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/contextual_doubt_sheet.dart';
import '../data/providers/eice_providers.dart';
import '../domain/entities/eice_data.dart';
import '../domain/repositories/eice_repository.dart';
import '../../../shared/widgets/flip_countdown.dart';
import 'widgets/payload_view.dart';
import 'widgets/readiness_card.dart';
import 'widgets/study_plan_calendar.dart';

// Kept at its old location: widget tests override the data source through
// this name, and the repository provider watches the same instance.
export '../data/providers/eice_providers.dart' show eiceRemoteProvider;

/// A 24-hour `HH:MM` the server will accept.
///
/// Kept pure so the commitment sheet and its unit test share one rule; the
/// previous implementation accepted `99:99` and silently replaced invalid
/// input with `21:30`.
bool isValidTargetTime(String raw) {
  final parts = raw.split(':');
  if (parts.length != 2 || parts[0].length != 2 || parts[1].length != 2) {
    return false;
  }
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  return hour != null &&
      hour >= 0 &&
      hour <= 23 &&
      minute != null &&
      minute >= 0 &&
      minute <= 59;
}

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

  Future<void> _openCreateGoalSheet() => _openGoalSheet();

  Future<void> _openEditGoalSheet(Map<String, dynamic> existingGoal) =>
      _openGoalSheet(existingGoal: existingGoal);

  Future<void> _openGoalSheet({Map<String, dynamic>? existingGoal}) async {
    final repo = ref.read(eiceRepositoryProvider);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateGoalSheet(repo: repo, existingGoal: existingGoal),
    );
    if (saved == true) {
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
            tooltip: l10n.eiceAskAiCoach,
            onPressed: () => showContextualDoubtSheet(
              context,
              surface: 'study_planner',
              questionPreview: 'Plan around my work schedule, multi-course load & upcoming exams',
            ),
            icon: const Icon(Icons.auto_awesome_rounded),
          ),
          IconButton(
            tooltip: l10n.eiceAddExamGoal,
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
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: _openCreateGoalSheet,
                icon: const Icon(Icons.flag_rounded, size: 16),
                label: Text(l10n.eiceNewExamGoal),
              ),
              OutlinedButton.icon(
                onPressed: () => showContextualDoubtSheet(
                  context,
                  surface: 'study_planner',
                  questionPreview: 'Build my schedule around my job hours or launch a verification quiz',
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: Text(l10n.eicePlanViaAiCoach),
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
            onEditExam: _openEditGoalSheet,
            onDeleteExam: repo.deleteExam,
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
    this.onEditExam,
    this.onDeleteExam,
    this.onReloadAll,
  });

  /// All enrolled courses in one server-merged plan.
  final Future<EicePayload?> Function() combinedPlan;
  final Future<EicePayload?> Function() coach;
  final Future<EicePayload?> Function(int examId) studyPlan;
  final Future<EicePayload?> Function(
    Map<String, dynamic>, {
    String? idempotencyKey,
  })?
  onCreateVerificationAttempt;
  final Future<EicePayload?> Function(
    Map<String, dynamic>, {
    String? idempotencyKey,
  })?
  onUpsertCommitment;
  final ValueChanged<Map<String, dynamic>>? onEditExam;
  final Future<void> Function(int examId)? onDeleteExam;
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
              if (data!.examSummaries.isNotEmpty) ...[
                for (final exam in data!.examSummaries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                exam['exam_name']?.toString() ??
                                    data!.examName ??
                                    l10n.eiceStudyPlan,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              if (exam['target_date'] != null)
                                Text(
                                  exam['target_date'].toString(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (widget.onEditExam != null && exam['id'] != null)
                          IconButton(
                            tooltip: l10n.eiceEditGoalTooltip,
                            visualDensity: VisualDensity.compact,
                            onPressed: busyAction
                                ? null
                                : () => widget.onEditExam!(exam),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                          ),
                        if (widget.onDeleteExam != null &&
                            (exam['id'] as num?) != null)
                          IconButton(
                            tooltip: l10n.eiceDeleteGoalTooltip,
                            visualDensity: VisualDensity.compact,
                            onPressed: busyAction
                                ? null
                                : () => _confirmDeleteExam(
                                    (exam['id'] as num).toInt(),
                                    exam['exam_name']?.toString() ?? '',
                                  ),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                  ),
              ] else if (data!.examName != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          data!.examName!,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                      if (widget.onEditExam != null && data!.examId != null)
                        IconButton(
                          tooltip: l10n.eiceEditGoalTooltip,
                          visualDensity: VisualDensity.compact,
                          onPressed: busyAction
                              ? null
                              : () => widget.onEditExam!(<String, dynamic>{
                                  'id': data!.examId,
                                  'exam_name': data!.examName,
                                  'target_date': data!.targetDate,
                                }),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                        ),
                      if (widget.onDeleteExam != null && data!.examId != null)
                        IconButton(
                          tooltip: l10n.eiceDeleteGoalTooltip,
                          visualDensity: VisualDensity.compact,
                          onPressed: busyAction
                              ? null
                              : () => _confirmDeleteExam(
                                  data!.examId!,
                                  data!.examName!,
                                ),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                ),
              FlipCountdown(
                targetDate: data!.targetDate,
                daysRemaining: data!.daysRemaining,
                timezoneLabel: data!.timezoneLabel,
              ),
              if (data!.commitments.isNotEmpty &&
                  data!.commitments.first['due_at_utc'] != null) ...[
                const SizedBox(height: 10),
                FlipCountdown(
                  targetDate: data!.commitments.first['due_at_utc']?.toString(),
                  daysRemaining: 0,
                  headerLabel:
                      '${data!.commitments.first['title'] ?? l10n.eiceDailyContractTitle} · ${data!.commitments.first['target_local_time'] ?? ''}',
                  timezoneLabel: data!.commitments.first['timezone']
                      ?.toString(),
                ),
              ],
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

  Future<void> _confirmDeleteExam(int examId, String examName) async {
    final del = widget.onDeleteExam;
    if (del == null || busyAction) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.eiceDeleteGoalTitle),
        content: Text(l10n.eiceDeleteGoalMessage(examName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.eiceDeleteGoalConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busyAction = true);
    try {
      await del(examId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.eiceGoalDeletedSnack)),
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
    final activeCommit = data?.commitments.isNotEmpty == true
        ? data!.commitments.first
        : null;
    final initialTime =
        activeCommit?['target_local_time']?.toString() ??
        data?.scientificScheduleMeta?['daily_cutoff_time']?.toString() ??
        '21:30';
    final initialQuestions =
        (activeCommit?['required_questions'] as num?)?.toInt() ?? 35;
    final initialMinutes =
        (activeCommit?['required_minutes'] as num?)?.toInt() ?? 90;

    final picked =
        await showModalBottomSheet<({String time, int questions, int minutes})>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => _CommitmentSheet(
            initialTime: initialTime,
            initialQuestions: initialQuestions,
            initialMinutes: initialMinutes,
          ),
        );
    if (picked == null || !mounted) return;

    setState(() => busyAction = true);
    try {
      await upsert(
        <String, dynamic>{
          'quiz_target_exam_id': ?examId,
          'target_local_time': picked.time,
          'required_questions': picked.questions,
          'required_minutes': picked.minutes,
        },
        idempotencyKey: 'eice-commit-${examId ?? 0}-${_uuid.v4()}',
      );
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.eiceContractLockedSnack)),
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
    final l10n = AppLocalizations.of(context)!;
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
    final primaryExamId =
        payload.examId ??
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
            child: Row(
              children: [
                const Icon(
                  Icons.verified_rounded,
                  size: 15,
                  color: AppColors.correctGreen,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.eiceBetaActiveBanner,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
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
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.45,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  comp['tier_label']?.toString() ?? l10n.eiceCompetitionTarget,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.eiceCompetitionSummary(
                    comp['vacant_posts']?.toString() ?? '—',
                    comp['estimated_applicants']?.toString() ?? '—',
                    comp['recommended_accuracy_target']?.toString() ?? '—',
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        if (budgets.isNotEmpty) ...[
          Text(
            l10n.eiceMultiCourseSplit,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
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
                    l10n.eiceTrackBudgetChip(
                      (b['exam_name'] ?? b['course_name'] ?? l10n.courses)
                          .toString(),
                      (b['allocated_questions'] as num?)?.toInt() ?? 0,
                      (b['allocated_minutes'] as num?)?.toInt() ?? 0,
                    ),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (windows.isNotEmpty) ...[
          Text(
            l10n.eiceScientificWindows,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          for (final w in windows.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: AppColors.brand,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.eiceStudyWindowRow(
                        w['window_local']?.toString() ?? '',
                        w['label']?.toString() ?? l10n.eiceDailyMinutesLabel,
                        (w['minutes'] as num?)?.toInt() ?? 0,
                        (w['questions'] as num?)?.toInt() ?? 0,
                      ),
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
                  const Icon(
                    Icons.notifications_active_rounded,
                    size: 15,
                    color: AppColors.goldShadow,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${a['title'] ?? a['type'] ?? ''} (${a['trigger_local'] ?? ''}): ${a['body'] ?? a['message'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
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
                      ? l10n.eiceTeacherAuditGap(claimGap.toStringAsFixed(0))
                      : l10n.eiceDailyContractTitle,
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
                      l10n.eiceCommitmentSummary(
                        c['local_date']?.toString() ?? '',
                        c['target_local_time']?.toString() ?? '',
                        (c['questions_completed'] as num?)?.toInt() ?? 0,
                        (c['required_questions'] as num?)?.toInt() ?? 0,
                        c['status']?.toString() ?? '—',
                      ),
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
              label: Text(
                busyAction ? l10n.commonStarting : l10n.eiceVerifyClaimQuiz,
              ),
            ),
            OutlinedButton.icon(
              onPressed: busyAction
                  ? null
                  : () => onLockCommitment(primaryExamId),
              icon: const Icon(Icons.lock_clock_rounded, size: 16),
              label: Text(l10n.eiceLockTodayTarget),
            ),
          ],
        ),
      ],
    );
  }
}

class _CreateGoalSheet extends ConsumerStatefulWidget {
  const _CreateGoalSheet({required this.repo, this.existingGoal});
  final EiceRepository repo;
  final Map<String, dynamic>? existingGoal;

  @override
  ConsumerState<_CreateGoalSheet> createState() => _CreateGoalSheetState();
}

class _CreateGoalSheetState extends ConsumerState<_CreateGoalSheet> {
  static const _uuid = Uuid();
  final _nameCtrl = TextEditingController();
  bool _initializedGoalName = false;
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
  final _cutoffTimeCtrl = TextEditingController(text: '21:30');
  int? _selectedCourseId;
  String _employmentStatus = 'working';
  String _chronotype = 'morning';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingGoal;
    if (existing != null) {
      final name = existing['exam_name']?.toString();
      if (name != null && name.isNotEmpty) _nameCtrl.text = name;
      final date = existing['target_date']?.toString();
      if (date != null && date.isNotEmpty) _dateCtrl.text = date;
      if (existing['daily_minutes'] != null) {
        _minutesCtrl.text = existing['daily_minutes'].toString();
      }
      if (existing['daily_question_goal'] != null) {
        _questionsCtrl.text = existing['daily_question_goal'].toString();
      }
      if (existing['vacant_posts'] != null) {
        _postsCtrl.text = existing['vacant_posts'].toString();
      }
      if (existing['estimated_applicants'] != null) {
        _applicantsCtrl.text = existing['estimated_applicants'].toString();
      }
      _selectedCourseId =
          (existing['course_id'] as num?)?.toInt() ??
          (existing['quiz_course_id'] as num?)?.toInt();
      final ws = existing['work_schedule'];
      if (ws is Map) {
        final emp = ws['employment_status']?.toString();
        _employmentStatus = (emp == 'student' || emp == 'full_time_prep')
            ? 'student'
            : 'working';
        final sStart = ws['shift_start']?.toString();
        if (sStart != null && sStart.isNotEmpty) _shiftStartCtrl.text = sStart;
        final sEnd = ws['shift_end']?.toString();
        if (sEnd != null && sEnd.isNotEmpty) _shiftEndCtrl.text = sEnd;
        final cutoff = ws['daily_cutoff_time']?.toString();
        if (cutoff != null && cutoff.isNotEmpty) _cutoffTimeCtrl.text = cutoff;
        _chronotype = ws['chronotype']?.toString() == 'night'
            ? 'night'
            : 'morning';
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedGoalName) {
      _initializedGoalName = true;
      if (widget.existingGoal == null && _nameCtrl.text.isEmpty) {
        _nameCtrl.text = AppLocalizations.of(context)!.eiceDefaultGoalName;
      }
    }
  }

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
    _cutoffTimeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(List<CourseCatalogEntry> courses) async {
    if (_saving) return;
    final courseId =
        _selectedCourseId ??
        (courses.isNotEmpty ? int.tryParse(courses.first.id) : null);
    if (courseId == null) {
      setState(() => _error = AppLocalizations.of(context)!.eiceNoData);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final cutoff = _cutoffTimeCtrl.text.trim();
    final payload = <String, dynamic>{
      'exam_name': _nameCtrl.text.trim(),
      'quiz_course_id': courseId,
      'target_date': _dateCtrl.text.trim(),
      'daily_question_goal': (int.tryParse(_questionsCtrl.text) ?? 45).clamp(
        1,
        500,
      ),
      'daily_minutes': (int.tryParse(_minutesCtrl.text) ?? 120).clamp(10, 720),
      'vacant_posts': int.tryParse(_postsCtrl.text),
      'estimated_applicants': int.tryParse(_applicantsCtrl.text),
      'work_schedule': <String, dynamic>{
        'employment_status': _employmentStatus,
        if (_employmentStatus != 'student') ...{
          'shift_start': _shiftStartCtrl.text.trim(),
          'shift_end': _shiftEndCtrl.text.trim(),
        },
        'daily_cutoff_time': cutoff.isNotEmpty ? cutoff : '21:30',
        'chronotype': _chronotype,
        'alerts_enabled': true,
      },
    };
    try {
      final existingId = (widget.existingGoal?['id'] as num?)?.toInt();
      if (existingId != null) {
        await widget.repo.updateExam(existingId, payload);
      } else {
        await widget.repo.createExam(
          payload,
          idempotencyKey: 'create-exam-${_uuid.v4()}',
        );
      }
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
    final l10n = AppLocalizations.of(context)!;
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final courses =
        ref.watch(coursesProvider).value ?? const <CourseCatalogEntry>[];
    final effectiveCourseId =
        _selectedCourseId ??
        (courses.isNotEmpty ? int.tryParse(courses.first.id) : null);
    final isEdit = widget.existingGoal != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + inset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEdit ? l10n.eiceEditGoalSheetTitle : l10n.eiceGoalSheetTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (courses.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                initialValue: effectiveCourseId,
                decoration: InputDecoration(
                  labelText: l10n.eiceCourseTrackLabel,
                  border: const OutlineInputBorder(),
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
              decoration: InputDecoration(
                labelText: l10n.eiceTargetExamNameLabel,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dateCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.eiceExamDateLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _minutesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.eiceDailyMinutesLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _questionsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.eiceDailyQuestionsLabel,
                      border: const OutlineInputBorder(),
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
                    decoration: InputDecoration(
                      labelText: l10n.eiceVacantPostsLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _applicantsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.eiceApplicantsLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _employmentStatus,
              decoration: InputDecoration(
                labelText: l10n.eiceRoutineLabel,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                DropdownMenuItem(
                  value: 'student',
                  child: Text(l10n.eiceRoutineStudent),
                ),
                DropdownMenuItem(
                  value: 'working',
                  child: Text(l10n.eiceRoutineWorking),
                ),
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
                      decoration: InputDecoration(
                        labelText: l10n.eiceJobStartLabel,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _shiftEndCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.eiceJobEndLabel,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _chronotype,
                    decoration: InputDecoration(
                      labelText: l10n.eicePeakFocusLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'morning',
                        child: Text(l10n.eicePeakMorning),
                      ),
                      DropdownMenuItem(
                        value: 'night',
                        child: Text(l10n.eicePeakNight),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _chronotype = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _cutoffTimeCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.eiceTargetTimeLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.wrongRed, fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : () => _submit(courses),
                child: Text(
                  _saving
                      ? l10n.eiceSavingGoal
                      : (isEdit
                            ? l10n.eiceUpdateGoalButton
                            : l10n.eiceSaveAndBuildSchedule),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommitmentSheet extends StatefulWidget {
  const _CommitmentSheet({
    required this.initialTime,
    required this.initialQuestions,
    required this.initialMinutes,
  });

  final String initialTime;
  final int initialQuestions;
  final int initialMinutes;

  @override
  State<_CommitmentSheet> createState() => _CommitmentSheetState();
}

class _CommitmentSheetState extends State<_CommitmentSheet> {
  late final TextEditingController _timeCtrl;
  late final TextEditingController _questionsCtrl;
  late final TextEditingController _minutesCtrl;
  String? _timeError;

  @override
  void initState() {
    super.initState();
    _timeCtrl = TextEditingController(text: widget.initialTime);
    _questionsCtrl = TextEditingController(text: '${widget.initialQuestions}');
    _minutesCtrl = TextEditingController(text: '${widget.initialMinutes}');
  }

  @override
  void dispose() {
    _timeCtrl.dispose();
    _questionsCtrl.dispose();
    _minutesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.eiceCommitSheetTitle,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _timeCtrl,
            keyboardType: TextInputType.datetime,
            onChanged: (_) {
              if (_timeError != null) setState(() => _timeError = null);
            },
            decoration: InputDecoration(
              labelText: l10n.eiceTargetTimeLabel,
              errorText: _timeError,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _questionsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.eiceRequiredQuestionsLabel,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _minutesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.eiceRequiredMinutesLabel,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.commonCancel),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  final rawTime = _timeCtrl.text.trim();
                  if (!isValidTargetTime(rawTime)) {
                    setState(() => _timeError = l10n.eiceTargetTimeInvalid);
                    return;
                  }
                  final qs =
                      (int.tryParse(_questionsCtrl.text) ??
                              widget.initialQuestions)
                          .clamp(1, 500);
                  final mins =
                      (int.tryParse(_minutesCtrl.text) ?? widget.initialMinutes)
                          .clamp(10, 720);
                  Navigator.of(context)
                      .pop((time: rawTime, questions: qs, minutes: mins));
                },
                child: Text(l10n.commonSave),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
