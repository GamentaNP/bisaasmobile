import '../../../../l10n/app_localizations.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../controllers/tutor_controller.dart';
import '../../domain/entities/tutor.dart';

/// AI Tutor chat — non-streaming POST /learning/ai-tutor/chat + fallback POST /learning/tutor.
/// Per AGENTS.md streaming is web-only; v1 shows typing indicator then full response.
/// Handles sentinels NO_DATA / RETRIEVAL_FAILED and degraded flag distinctly.
class TutorChatScreen extends ConsumerStatefulWidget {
  const TutorChatScreen({super.key});

  @override
  ConsumerState<TutorChatScreen> createState() => _TutorChatScreenState();
}

class _TutorChatScreenState extends ConsumerState<TutorChatScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    await ref.read(tutorChatControllerProvider.notifier).send(text);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(tutorChatControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tutorTitle),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'clear')
                ref.read(tutorChatControllerProvider.notifier).clear();
              if (v == 'plan') context.go('/tutor/plan');
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'plan',
                child: Row(
                  children: [
                    const Icon(Icons.assignment_rounded, size: 18),
                    const SizedBox(width: 8),
                    Text(l10n.tutorStudyPlan),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 18),
                    SizedBox(width: 8),
                    Text(l10n.tutorClearChat),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Sentinel / degraded banners — distinct per spec
          if (state.hasDegradedBanner)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: state.isNoData
                  ? AppColors.xpGold.withValues(alpha: 0.12)
                  : state.isRetrievalFailed
                  ? AppColors.wrongRed.withValues(alpha: 0.08)
                  : AppColors.brand.withValues(alpha: 0.08),
              child: Row(
                children: [
                  Icon(
                    state.isNoData
                        ? Icons.info_outline_rounded
                        : state.isRetrievalFailed
                        ? Icons.cloud_off_rounded
                        : Icons.tips_and_updates_rounded,
                    size: 16,
                    color: state.isNoData
                        ? AppColors.xpGold
                        : state.isRetrievalFailed
                        ? AppColors.wrongRed
                        : AppColors.brand,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.isNoData
                          ? l10n.tutorNotEnoughHistory
                          : state.isRetrievalFailed
                          ? l10n.tutorRetrievalFailed
                          : l10n.tutorDegradedNote,
                      style: TextStyle(
                        fontSize: 12,
                        color: state.isNoData
                            ? AppColors.xpGold
                            : state.isRetrievalFailed
                            ? AppColors.wrongRed
                            : AppColors.brandDark,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (state.error != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              color: AppColors.wrongRed.withValues(alpha: 0.08),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: AppColors.wrongRed,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.error!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.wrongRed,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref
                        .read(tutorChatControllerProvider.notifier)
                        .clearError(),
                    child: Text(l10n.tutorDismiss),
                  ),
                ],
              ),
            ),
          // One pending indicator only — the spinner row below the transcript.
          // A second banner here used to show `tutorWriting` at the same time,
          // so a send rendered two competing "still working" signals.
          Expanded(
            child: state.messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.brand.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.smart_toy_rounded,
                              size: 32,
                              color: AppColors.brand,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.tutorAskAnything,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.tutorChatExplain,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              _SuggestionChip(
                                label: l10n.tutorExample1,
                                onTap: () =>
                                    _fillAndSend(l10n.tutorExampleProctor),
                              ),
                              _SuggestionChip(
                                label: l10n.tutorExample2,
                                onTap: () =>
                                    _fillAndSend(l10n.tutorExamplePlanWeek),
                              ),
                              _SuggestionChip(
                                label: l10n.tutorExample3,
                                onTap: () => context.go('/tutor/plan'),
                              ),
                              _SuggestionChip(
                                label: l10n.tutorChipEngGoal,
                                onTap: () => _fillAndSend(
                                  'Set my target exam: Civil Engineering in 90 days, 50 vacant posts, 10000 applicants, working 09:00-17:00, give scientific schedule',
                                ),
                              ),
                              _SuggestionChip(
                                label: l10n.tutorChipVerifyClaim,
                                onTap: () => _fillAndSend(
                                  'Check what topics I claimed vs verified and generate a verification quiz',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(12),
                    itemCount: state.messages.length,
                    itemBuilder: (context, i) {
                      final m = state.messages[i];
                      return _MessageBubble(message: m);
                    },
                  ),
          ),
          if (state.isSending)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text(
                    l10n.tutorTyping,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: l10n.tutorInputHint,
                        hintStyle: const TextStyle(fontSize: 13),
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    label: l10n.a11ySend,
                    button: true,
                    child: FilledButton(
                      onPressed: state.isSending ? null : _send,
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: const EdgeInsets.all(12),
                      ),
                      child: const Icon(Icons.send_rounded, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _fillAndSend(String text) {
    _controller.text = text;
    _send();
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final TutorMessage message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isUser = message.isUser;
    final theme = Theme.of(context);
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        decoration: BoxDecoration(
          color: isUser
              ? AppColors.brand.withValues(alpha: 0.14)
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16).copyWith(
            bottomRight: isUser ? const Radius.circular(4) : null,
            bottomLeft: !isUser ? const Radius.circular(4) : null,
          ),
          border: Border.all(
            color: isUser
                ? AppColors.brand.withValues(alpha: 0.2)
                : Colors.transparent,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.content,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: theme.colorScheme.onSurface,
              ),
            ),
            for (final act in message.actions) ...[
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
                        '${act.title ?? 'Action Ready'}${act.questionCount != null ? ' (${act.questionCount} Qs)' : ''}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (act.attemptId != null)
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            context.push('/quiz/attempt/${act.attemptId}'),
                        icon: const Icon(Icons.play_arrow_rounded, size: 16),
                        label: Text(l10n.commonStart),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: () => context.push('/eice'),
                        icon: const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                        ),
                        label: Text(l10n.tutorActionPlanner),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onPressed: onTap,
      backgroundColor: Theme.of(context).colorScheme.surface,
      side: BorderSide(
        color: Theme.of(context).colorScheme.outlineVariant
            .withValues(alpha: 0.5),
      ),
    );
  }
}
