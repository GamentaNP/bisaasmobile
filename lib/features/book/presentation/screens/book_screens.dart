import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/feature_bridges.dart';
import '../../../../app/localization/locale_controller.dart';
import '../../../../app/theme/script_fonts.dart';
import '../../../../core/logging/app_logger.dart';
import '../../domain/entities/book.dart';
import '../controllers/book_controller.dart';
import '../../../../l10n/app_localizations.dart';

/// Book catalog. Public server-side, so it must render signed out.
class BookCatalogScreen extends ConsumerStatefulWidget {
  const BookCatalogScreen({super.key});

  @override
  ConsumerState<BookCatalogScreen> createState() => _BookCatalogScreenState();
}

class _BookCatalogScreenState extends ConsumerState<BookCatalogScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(bookCatalogControllerProvider);
    final notifier = ref.read(bookCatalogControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.booksTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: l10n.booksSearch,
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onSubmitted: notifier.search,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: notifier.refresh,
              child: _body(context, state, notifier),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, BookCatalogState state, BookCatalogController notifier) {
    final l10n = AppLocalizations.of(context)!;
    if (state.isLoading && state.books.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null && state.books.isEmpty) {
      return _Message(
        text: state.error!,
        actionLabel: l10n.retry,
        onAction: notifier.refresh,
      );
    }
    if (state.isEmpty) {
      return _Message(
        text: state.query.isEmpty
            ? l10n.booksNonePublished
            : l10n.booksNoMatch(state.query),
        actionLabel: state.query.isEmpty ? l10n.retry : l10n.libraryClearSearch,
        onAction: state.query.isEmpty ? notifier.refresh : () => notifier.search(''),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: state.books.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _BookCard(book: state.books[i]),
    );
  }
}

class _BookCard extends ConsumerWidget {
  const _BookCard({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final title = book.title;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/books/${book.slug}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ScriptFonts.forText(theme.textTheme.titleMedium ?? const TextStyle(), title)),
              if (book.subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(book.subtitle!, style: theme.textTheme.bodySmall),
                ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (book.disciplineLabel != null) _Meta(book.disciplineLabel!),
                  if (book.totalPages > 0) _Meta('${book.totalPages} pages'),
                  if (book.totalChapters > 0) _Meta('${book.totalChapters} chapters'),
                  if (book.estimatedReadHours > 0)
                    _Meta('${book.estimatedReadHours.toStringAsFixed(0)} h'),
                  if (book.costsCoins) _Meta('${book.coinUnlockPrice} coins'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One book: metadata, progress, and the chapter list with its access state.
class BookDetailScreen extends ConsumerWidget {
  const BookDetailScreen({required this.slug, super.key});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(bookDetailControllerProvider(slug));
    final notifier = ref.read(bookDetailControllerProvider(slug).notifier);
    final theme = Theme.of(context);
    final preferNative =
        (ref.watch(localeProvider)?.languageCode ?? 'en') != 'en';

    if (state.isLoading && state.book == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (state.error != null && state.book == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _Message(text: state.error!, actionLabel: l10n.retry, onAction: notifier.load),
      );
    }

    final book = state.book;
    if (book == null) return const SizedBox.shrink();

    final progress = state.progress;
    return Scaffold(
      appBar: AppBar(title: Text(book.title, overflow: TextOverflow.ellipsis)),
      body: RefreshIndicator(
        onRefresh: () => notifier.load(force: true),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              book.title,
              style: ScriptFonts.forText(theme.textTheme.headlineSmall ?? const TextStyle(), book.title),
            ),
            if (book.authorName != null)
              Text(book.authorName!, style: theme.textTheme.bodyMedium),
            if (book.publisherName != null)
              Text(book.publisherName!, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                if (book.disciplineLabel != null) _Meta(book.disciplineLabel!),
                if (book.targetExam != null) _Meta(book.targetExam!),
                if (book.totalPages > 0) _Meta('${book.totalPages} pages'),
                if (book.totalFormulas > 0) _Meta('${book.totalFormulas} formulas'),
                if (book.totalNumericals > 0) _Meta('${book.totalNumericals} numericals'),
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: progress.completionPercentage.clamp(0, 1)),
              const SizedBox(height: 6),
              Text(
                l10n.booksProgress(progress.completionPercentage.toStringAsFixed(0), progress.currentPageNumber ?? '—'),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (state.error != null) ...[
              const SizedBox(height: 12),
              Text(
                state.error!,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
            ],
            const Divider(height: 32),
            Text(l10n.booksChapters, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (book.chapters.isEmpty)
              Text(l10n.booksNoChapters, style: theme.textTheme.bodySmall)
            else
              ...book.chapters.map(
                (c) => _ChapterTile(
                  chapter: c,
                  preferNative: preferNative,
                  unlocking: state.unlockingChapterId == c.id,
                  onOpen: () => _openChapter(context, ref, book, c),
                  onUnlock: () => notifier.unlockChapter(c.id),
                ),              ),
          ],
        ),
      ),
    );
  }

  /// Enters the reader at the server's saved position when there is one, so a
  /// returning reader lands where they left off rather than at page 1.
  Future<void> _openChapter(BuildContext context, WidgetRef ref, Book book, BookChapter chapter) async {
    final l10n = AppLocalizations.of(context)!;
    // The recommended test for a chapter is the payoff for finishing it, so it is
    // offered alongside the reader rather than hidden behind a separate flow.
    // Null is a normal answer: not every chapter has one.
    ContentQuiz? quiz;
    try {
      quiz = await ref
          .read(contentQuizRemoteDataSourceProvider)
          .getRecommended(book.slug, chapter.id);
    } catch (e) {
      // A failed recommendation must never block the reader.
      AppLogger.w('recommended test unavailable: $e');
    }
    if (!context.mounted) return;

    // A final local lets Dart promote the model inside the sheet builder.
    final recommendedQuiz = quiz;
    if (recommendedQuiz != null) {
      final takeTest = await showModalBottomSheet<bool>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.booksChapterTest, style: Theme.of(sheetContext).textTheme.titleLarge),
                const SizedBox(height: 8),
                // The server's own status, not an optimistic "your test is ready".
                Text(quizStatusLabel(l10n, recommendedQuiz)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    FilledButton(
                      // Close the sheet, then let the caller open the reader.
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                      child: Text(l10n.booksReadChapter),
                    ),
                    if (recommendedQuiz.canStart) ...[
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop(true);
                          context.push('/numericals/${chapter.id}/practice');
                        },
                        child: Text(l10n.booksTakeTest(recommendedQuiz.questionCount)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      // Taking the test already navigated away; the reader stays available
      // behind this sheet for every other outcome, including dismissal.
      if (takeTest == true) return;
      if (!context.mounted) return;
    }

    final progress = ref.read(bookDetailControllerProvider(slug)).progress;
    final page = progress?.currentPageNumber ?? chapter.startPage ?? 1;
    final topicId = progress?.currentTopicId ?? chapter.topics.firstOrNull?.id;
    if (topicId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.booksNoTopics)),
      );
      return;
    }
    await context.push(
      '/books/${book.slug}/read?book=${book.id}&topic=$topicId&page=$page',
    );
  }
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({
    required this.chapter,
    required this.preferNative,
    required this.unlocking,
    required this.onOpen,
    required this.onUnlock,
  });

  final BookChapter chapter;
  final bool preferNative;
  final bool unlocking;
  final VoidCallback onOpen;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final title = chapter.titleFor(preferNative: preferNative);
    final range = chapter.pageRangeLabel(l10n);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: ScriptFonts.forText(theme.textTheme.bodyLarge ?? const TextStyle(), title)),
      subtitle: Text(
        [
          ?range,
          if (chapter.estimatedReadMinutes != null) '${chapter.estimatedReadMinutes} min',
          if (chapter.isFreePreview) 'Free preview',
        ].join('  ·  '),
        style: theme.textTheme.labelSmall,
      ),
      trailing: unlocking
          ? const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : chapter.costsCoins
              ? TextButton(
                  onPressed: onUnlock,
                  child: Text(l10n.coinsBalance(chapter.coinUnlockPrice ?? 0)),
                )
              : const Icon(Icons.chevron_right),
      onTap: chapter.costsCoins ? onUnlock : onOpen,
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.circle,
          size: 4,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 6),
        Text(text, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.actionLabel, required this.onAction});

  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 48),
        Icon(Icons.menu_book_outlined, size: 48, color: Theme.of(context).colorScheme.outline),
        const SizedBox(height: 16),
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.tonal(
            onPressed: onAction,
            child: Text(actionLabel),
          ),
        ),
      ],
    );
  }
}

/// The quiz's generation state in the user's language. The copy lives here,
/// next to the widget that renders it — the entity is pure Dart and cannot
/// reach the localisations.
String quizStatusLabel(AppLocalizations l10n, ContentQuiz quiz) =>
    switch (quiz.generationStatus) {
      GenerationStatus.ready => quiz.questionIds.isEmpty
          ? l10n.contentQuizReadyEmpty
          : l10n.contentQuizReady,
      GenerationStatus.generating => l10n.contentQuizGenerating,
      GenerationStatus.failed => l10n.contentQuizFailed,
      GenerationStatus.pending => l10n.contentQuizPending,
    };
