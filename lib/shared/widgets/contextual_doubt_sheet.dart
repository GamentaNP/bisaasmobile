import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

class DoubtActionCard {
  const DoubtActionCard({
    required this.type,
    this.attemptId,
    this.title,
    this.questionCount,
    this.launchUrl,
  });

  final String type;
  final int? attemptId;
  final String? title;
  final int? questionCount;
  final String? launchUrl;
}

class _DoubtTurn {
  const _DoubtTurn({
    required this.isUser,
    required this.text,
    this.actions = const [],
    this.fallback = false,
  });

  final bool isUser;
  final String text;
  final List<DoubtActionCard> actions;
  final bool fallback;
}

/// Reusable bottom sheet calling `POST /quiz/ai-tutor/doubt` directly from any
/// mistake card, review screen, result screen, or live practice feedback.
Future<void> showContextualDoubtSheet(
  BuildContext context, {
  required String surface,
  int? questionId,
  int? attemptId,
  int? courseId,
  int? examId,
  int? syllabusNodeId,
  String? studentAnswer,
  String? questionPreview,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ContextualDoubtSheet(
      surface: surface,
      questionId: questionId,
      attemptId: attemptId,
      courseId: courseId,
      examId: examId,
      syllabusNodeId: syllabusNodeId,
      studentAnswer: studentAnswer,
      questionPreview: questionPreview,
    ),
  );
}

class _ContextualDoubtSheet extends ConsumerStatefulWidget {
  const _ContextualDoubtSheet({
    required this.surface,
    this.questionId,
    this.attemptId,
    this.courseId,
    this.examId,
    this.syllabusNodeId,
    this.studentAnswer,
    this.questionPreview,
  });

  final String surface;
  final int? questionId;
  final int? attemptId;
  final int? courseId;
  final int? examId;
  final int? syllabusNodeId;
  final String? studentAnswer;
  final String? questionPreview;

  @override
  ConsumerState<_ContextualDoubtSheet> createState() =>
      _ContextualDoubtSheetState();
}

class _ContextualDoubtSheetState extends ConsumerState<_ContextualDoubtSheet> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_DoubtTurn> _turns = [];
  String? _conversationId;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(String message) async {
    final clean = message.trim();
    if (clean.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
      _turns.add(_DoubtTurn(isUser: true, text: clean));
    });
    _inputCtrl.clear();

    try {
      final dio = ref.read(dioProvider);
      final res = await dio.post<Map<String, dynamic>>(
        '/quiz/ai-tutor/doubt',
        data: <String, dynamic>{
          'message': clean,
          if (_conversationId != null) 'conversation_id': _conversationId,
          'surface': widget.surface,
          if (widget.questionId != null) 'question_id': widget.questionId,
          if (widget.attemptId != null) 'attempt_id': widget.attemptId,
          if (widget.courseId != null) 'course_id': widget.courseId,
          if (widget.examId != null) 'exam_id': widget.examId,
          if (widget.syllabusNodeId != null)
            'syllabus_node_id': widget.syllabusNodeId,
          if (widget.studentAnswer != null &&
              widget.studentAnswer!.trim().isNotEmpty)
            'student_answer': widget.studentAnswer,
        },
      );

      final root = res.data ?? const <String, dynamic>{};
      final data = root['data'] is Map<String, dynamic>
          ? root['data'] as Map<String, dynamic>
          : root;

      final conv = data['conversation_id']?.toString();
      if (conv != null && conv.isNotEmpty) {
        _conversationId = conv;
      }

      final actionsRaw = data['actions'];
      final actions = <DoubtActionCard>[];
      if (actionsRaw is List) {
        for (final item in actionsRaw.whereType<Map<dynamic, dynamic>>()) {
          final m = Map<String, dynamic>.from(item);
          actions.add(
            DoubtActionCard(
              type: (m['type'] ?? '').toString(),
              attemptId: (m['attempt_id'] as num?)?.toInt(),
              title: (m['title'] ?? m['exam_name'])?.toString(),
              questionCount: (m['question_count'] as num?)?.toInt(),
              launchUrl: m['launch_url']?.toString(),
            ),
          );
        }
      }

      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      setState(() {
        _sending = false;
        _turns.add(
          _DoubtTurn(
            isUser: false,
            text: (data['reply'] ?? l10n.doubtDefaultReply).toString(),
            actions: actions,
            fallback: data['fallback'] == true,
          ),
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.brand.withValues(alpha: 0.14),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: AppColors.brand,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.doubtSheetTitle,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          widget.questionPreview ?? l10n.doubtSheetSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(),
            if (_turns.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final chip in const [
                      'Why was my answer wrong?',
                      'Explain the formula / principle step-by-step',
                      'Give me a 10-question micro quiz on this',
                    ])
                      ActionChip(
                        label: Text(chip, style: const TextStyle(fontSize: 12)),
                        onPressed: _sending ? null : () => _send(chip),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.all(16),
                itemCount: _turns.length,
                itemBuilder: (context, idx) {
                  final t = _turns[idx];
                  return Align(
                    alignment: t.isUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.84,
                      ),
                      decoration: BoxDecoration(
                        color: t.isUser
                            ? AppColors.brand
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.text,
                            style: TextStyle(
                              fontSize: 13,
                              color: t.isUser
                                  ? Colors.white
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                          for (final act in t.actions) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.brand.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${act.title ?? 'Generated Quiz'}${act.questionCount != null ? ' (${act.questionCount} Qs)' : ''}',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  if (act.attemptId != null)
                                    FilledButton.tonalIcon(
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        context.push(
                                          '/quiz/attempt/${act.attemptId}',
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 16,
                                      ),
                                      label: Text(l10n.commonStart),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.wrongRed,
                    fontSize: 12,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      decoration: InputDecoration(
                        hintText: l10n.doubtInputHint,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: _send,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : () => _send(_inputCtrl.text),
                    icon: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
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
