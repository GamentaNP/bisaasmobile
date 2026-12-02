import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/localization/l10n.dart';
import '../../../../app/localization/locale_controller.dart';
import '../../../../app/providers.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/script_fonts.dart';
import '../../domain/entities/syllabus.dart';
import '../controllers/syllabus_controller.dart';
import '../../../../l10n/app_localizations.dart';

/// The syllabus tree for one version.
///
/// The server returns the whole nested graph in one call, cached for 24h keyed
/// on `structure_hash`, so expansion is pure local state — no request per tap.
class SyllabusTreeScreen extends ConsumerStatefulWidget {
  const SyllabusTreeScreen({required this.versionPublicId, super.key});

  /// The version's `public_id`. The route binds on this, not on `version_code`.
  final String versionPublicId;

  @override
  ConsumerState<SyllabusTreeScreen> createState() => _SyllabusTreeScreenState();
}

class _SyllabusTreeScreenState extends ConsumerState<SyllabusTreeScreen> {
  /// Node ids the user has opened, so expansion survives a rebuild and a
  /// refresh. Keyed on id because two versions may share a code.
  final Set<int> _expanded = <int>{};
  String _query = '';
  int? _launchingNodeId;
  static const _uuid = Uuid();

  Future<void> _launchTargetedQuiz(SyllabusNode node, String scopeLevel) async {
    if (_launchingNodeId != null) return;
    setState(() => _launchingNodeId = node.id);
    try {
      final dio = ref.read(dioProvider);
      final key = 'syllabus-${node.id}-$scopeLevel-${_uuid.v4()}';
      final res = await dio.post<Map<String, dynamic>>(
        '/quiz/study-planner/verification-attempts',
        data: <String, dynamic>{
          'syllabus_node_id': node.id,
          'scope_level': scopeLevel,
          'question_count': scopeLevel == 'micro' ? 10 : 20,
          'mode': scopeLevel == 'verification' ? 'exam' : 'practice',
        },
        options: Options(headers: {'Idempotency-Key': key}),
      );
      final body = res.data ?? const <String, dynamic>{};
      final data = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : body;
      final attemptId = (data['attempt_id'] as num?)?.toInt();
      if (attemptId != null && mounted) {
        unawaited(context.push('/quiz/attempt/$attemptId'));
      } else if (mounted) {
        unawaited(context.push('/quiz/browse?syllabus_node_id=${node.id}'));
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.syllabusStartQuizError(scopeLevel, e))),
        );
      }
    } finally {
      if (mounted) setState(() => _launchingNodeId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(
      syllabusTreeControllerProvider(widget.versionPublicId),
    );
    final notifier = ref.read(
      syllabusTreeControllerProvider(widget.versionPublicId).notifier,
    );
    final preferNative = _preferNative(ref);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.syllabusTitle),
        actions: [
          IconButton(
            tooltip: l10n.streakRefresh,
            onPressed: notifier.refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: state.isLoading && state.tree == null
          ? const Center(child: CircularProgressIndicator())
          : state.error != null && state.tree == null
          ? _ErrorView(
              message: state.error!,
              onRetry: () => notifier.load(widget.versionPublicId, force: true),
            )
          : _body(context, state, preferNative),
      bottomNavigationBar: _SearchBar(
        onChanged: (v) => setState(() => _query = v),
      ),
    );
  }

  bool _preferNative(WidgetRef ref) {
    final code = ref.watch(localeProvider)?.languageCode;
    return code != null && code != 'en';
  }

  Widget _body(
    BuildContext context,
    SyllabusTreeState state,
    bool preferNative,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final tree = state.tree;
    if (tree == null || tree.isEmpty) {
      return _EmptyView(message: l10n.syllabusNoNodes);
    }

    final matches = _query.trim().isEmpty ? null : tree.search(_query);

    if (matches != null) {
      if (matches.isEmpty) {
        return _EmptyView(message: l10n.syllabusNoTopicMatch(_query));
      }
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: matches.length,
        itemBuilder: (context, i) => _NodeRow(
          node: matches[i],
          expandedIds: _expanded,
          forceExpanded: true,
          onToggleNode: (id) => setState(() {
            if (!_expanded.remove(id)) _expanded.add(id);
          }),
          onOpenNode: _openQuestions,
          onLaunchScope: _launchTargetedQuiz,
          launchingNodeId: _launchingNodeId,
          preferNative: preferNative,
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        _Summary(tree: tree),
        if (state.blueprintError != null)
          _BlueprintError(
            message: state.blueprintError!,
            onRetry: () => ref
                .read(
                  syllabusTreeControllerProvider(widget.versionPublicId)
                      .notifier,
                )
                .load(widget.versionPublicId, force: true),
          )
        else if (state.blueprints.isNotEmpty)
          _BlueprintPanel(blueprints: state.blueprints),
        const Divider(height: 1),
        for (final node in tree.nodes)
          _NodeRow(
            node: node,
            expandedIds: _expanded,
            onToggleNode: (id) => setState(() {
              if (!_expanded.remove(id)) _expanded.add(id);
            }),
            onOpenNode: _openQuestions,
            onLaunchScope: _launchTargetedQuiz,
            launchingNodeId: _launchingNodeId,
            preferNative: preferNative,
          ),
      ],
    );
  }

  /// Hands the node to the existing quiz corpus route. Node questions are served
  /// by the server with answer keys stripped, so this stays a read.
  void _openQuestions(SyllabusNode node) {
    context.push('/quiz/browse?syllabus_node_id=${node.id}');
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.tree});

  final SyllabusTree tree;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // The version card advertises the full topic count while a depth-scoped tree
    // request returns only what it fetched, so the label says which it is rather
    // than letting the two numbers appear to contradict each other.
    final topicsLabel = tree.depthLimited
        ? l10n.syllabusTopicsLoaded
        : l10n.syllabusTopicsLabel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          _Stat(value: '${tree.nodeCount}', label: topicsLabel),
          const SizedBox(width: 24),
          _Stat(
            value: '${tree.examinableNodeCount}',
            label: l10n.syllabusExaminable,
          ),
          const SizedBox(width: 24),
          _Stat(
            value: '${tree.totalQuestionCount}',
            label: l10n.syllabusQuestions,
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: theme.textTheme.titleLarge),
        Text(label, style: theme.textTheme.labelSmall),
      ],
    );
  }
}

/// Non-fatal blueprint-panel failure: the tree stays usable, and the panel is
/// never silently rendered as "no blueprints".
class _BlueprintError extends StatelessWidget {
  const _BlueprintError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.error_outline_rounded, color: AppColors.wrongRed),
      title: Text(message),
      trailing: TextButton(
        onPressed: onRetry,
        child: Text(appL10n().retry),
      ),
    );
  }
}

/// Paper blueprints: how the marks are actually distributed.
///
/// This is the authority on marks, which is why `marks_hint` on a node is
/// advisory. Two things this renders honestly rather than smoothing over: a
/// section with no letter (the unnamed trailing "Part II") keeps its name instead
/// of rendering a blank chip, and a paper whose sections do not sum to its
/// declared total says so.
class _BlueprintPanel extends StatelessWidget {
  const _BlueprintPanel({required this.blueprints});

  final List<SyllabusBlueprint> blueprints;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return ExpansionTile(
      title: Text(
        l10n.syllabusPaperBlueprint,
        style: theme.textTheme.titleSmall,
      ),
      subtitle: Text(
        blueprints.length == 1
            ? blueprints.first.name
            : l10n.syllabusPapersCount(blueprints.length),
        style: theme.textTheme.labelSmall,
      ),
      children: [
        for (final paper in blueprints)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _PaperBody(paper: paper),
          ),
      ],
    );
  }
}

class _PaperBody extends StatelessWidget {
  const _PaperBody({required this.paper});

  final SyllabusBlueprint paper;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.syllabusMarksQuestions(
            _num(paper.totalMarks),
            paper.totalQuestions,
          ),
          style: theme.textTheme.bodyMedium,
        ),
        if (paper.negativeMarkingMode != null &&
            paper.negativeMarkingMode != 'none')
          Text(
            l10n.syllabusNegativeMarking(paper.negativeMarkingMode ?? '—'),
            style: theme.textTheme.labelSmall,
          ),
        const SizedBox(height: 8),
        for (final s in paper.sections)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                // A null section_code is the unnamed trailing part, so the name
                // leads rather than rendering as an empty " · Part II".
                Expanded(
                  child: Text(
                    s.sectionCode == null
                        ? s.name
                        : '${s.sectionCode} · ${s.name}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Text(
                  l10n.syllabusMarks(_num(s.marks)),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        if (!paper.marksReconcile)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              l10n.syllabusBlueprintMismatch,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        if (paper.rules.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            l10n.syllabusCoversTopics(paper.rules.length),
            style: theme.textTheme.labelSmall,
          ),
        ],
      ],
    );
  }
}

/// Whole numbers lose the trailing `.0` that Dart prints for a double.
String _num(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

class _NodeRow extends StatelessWidget {
  const _NodeRow({
    required this.node,
    required this.expandedIds,
    required this.onOpenNode,
    required this.preferNative,
    required this.onLaunchScope,
    this.launchingNodeId,
    this.onToggleNode,
    this.forceExpanded = false,
  });

  final SyllabusNode node;
  final Set<int> expandedIds;
  final ValueChanged<int>? onToggleNode;
  final ValueChanged<SyllabusNode> onOpenNode;
  final bool preferNative;
  final Future<void> Function(SyllabusNode node, String scopeLevel)
  onLaunchScope;
  final int? launchingNodeId;
  final bool forceExpanded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final title = _title(preferNative);
    final indent = 16.0 + (node.depth.clamp(0, 5) * 14);
    final isLaunching = launchingNodeId == node.id;
    final expanded = forceExpanded || expandedIds.contains(node.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: node.hasChildren && onToggleNode != null
              ? () => onToggleNode!(node.id)
              : null,
          child: Padding(
            padding: EdgeInsets.fromLTRB(indent, 10, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (node.hasChildren)
                      Icon(
                        expanded ? Icons.expand_more : Icons.chevron_right,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      )
                    else
                      const SizedBox(width: 20),
                    const SizedBox(width: 4),
                    if (node.nodeCode != null && node.nodeCode!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brand.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          node.nodeCode!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.brand,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: ScriptFonts.forText(
                              theme.textTheme.bodyLarge ?? const TextStyle(),
                              title,
                            ),
                          ),
                          if (_meta.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                _meta,
                                style: theme.textTheme.labelSmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (node.questionCount > 0)
                      TextButton(
                        onPressed: () => onOpenNode(node),
                        child: Text(l10n.practice),
                      ),
                  ],
                ),
                if (node.questionCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 24, top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            isLaunching
                                ? l10n.commonStarting
                                : l10n.syllabusMicro10Qs,
                            style: const TextStyle(fontSize: 11),
                          ),
                          avatar: const Icon(Icons.bolt_rounded, size: 14),
                          onPressed: isLaunching
                              ? null
                              : () => onLaunchScope(node, 'micro'),
                        ),
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            l10n.syllabusChapterTest,
                            style: const TextStyle(fontSize: 11),
                          ),
                          avatar: const Icon(Icons.quiz_outlined, size: 14),
                          onPressed: isLaunching
                              ? null
                              : () => onLaunchScope(node, 'chapter'),
                        ),
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            l10n.syllabusVerifyClaim,
                            style: const TextStyle(fontSize: 11),
                          ),
                          avatar: const Icon(Icons.verified_outlined, size: 14),
                          onPressed: isLaunching
                              ? null
                              : () => onLaunchScope(node, 'verification'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (expanded)
          for (final child in node.children)
            _NodeRow(
              node: child,
              expandedIds: expandedIds,
              onToggleNode: onToggleNode,
              onOpenNode: onOpenNode,
              onLaunchScope: onLaunchScope,
              launchingNodeId: launchingNodeId,
              preferNative: preferNative,
            ),
      ],
    );
  }

  String _title(bool preferNative) {
    if (preferNative &&
        node.titleNe != null &&
        node.titleNe!.trim().isNotEmpty) {
      return node.titleNe!;
    }
    return node.title;
  }

  /// Counts the server computed. Never recomputed locally: a client's own
  /// coverage arithmetic would be a guess presented as fact.
  String get _meta {
    final parts = <String>[];
    if (node.nodeCode != null) parts.add(node.nodeCode!);
    if (node.questionCount > 0) parts.add('${node.questionCount} Q');
    if (node.materialCount > 0) parts.add('${node.materialCount} files');
    final marks = node.marksLabel;
    if (marks != null) parts.add('$marks marks');
    if (node.isExaminable) parts.add('examinable');
    return parts.join('  ·  ');
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: TextField(
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: l10n.syllabusSearchTopics,
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 48),
        Icon(
          Icons.cloud_off,
          size: 48,
          color: Theme.of(context).colorScheme.outline,
        ),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.tonalIcon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.retry),
          ),
        ),
      ],
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 48),
        Icon(
          Icons.account_tree_outlined,
          size: 48,
          color: Theme.of(context).colorScheme.outline,
        ),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center),
      ],
    );
  }
}
