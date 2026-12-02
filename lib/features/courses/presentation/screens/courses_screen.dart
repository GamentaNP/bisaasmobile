import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/analytics/analytics_service.dart';
import '../../../../core/consent/consent_gate.dart';

import '../../data/corpus_availability.dart';
import '../../data/providers/courses_providers.dart';
import '../../domain/entities/course_catalog.dart';
import '../../../../shared/utils/display_name.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/page_controls.dart';
import '../../../../l10n/app_localizations.dart';

/// Cards per page. The server publishes the catalog as one unpaginated list,
/// so paging happens here — a player must be able to see how much is left
/// instead of scrolling 90+ tiles of bulk-imported academic courses.
const _coursesPerPage = 24;

class CoursesScreen extends ConsumerStatefulWidget {
  const CoursesScreen({super.key});

  @override
  ConsumerState<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends ConsumerState<CoursesScreen> {
  String _query = '';
  String _selectedDomain = 'all';
  bool _enrolledOnly = false;
  final Set<String> _busyIds = <String>{};
  int _page = 0;

  void _onQuery(String q) {
    setState(() {
      _query = q;
      _page = 0;
    });
  }

  Future<void> _toggleEnroll(CourseCatalogEntry course) async {
    if (_busyIds.contains(course.id)) return;
    setState(() => _busyIds.add(course.id));
    try {
      final repo = ref.read(coursesRepositoryProvider);
      if (course.isEnrolled) {
        await repo.unenrollCourse(course.id);
      } else {
        await repo.enrollCourse(course.id);
      }
      ref.invalidate(coursesProvider);
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.coursesEnrollError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(course.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final coursesAsync = ref.watch(coursesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.courses)),
      body: coursesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          message: l10n.coursesLoadFailed,
          onRetry: () => ref.invalidate(coursesProvider),
        ),
        data: (courses) {
          if (courses.isEmpty) {
            return EmptyState(
              icon: Icons.menu_book_outlined,
              title: l10n.coursesNone,
              subtitle: l10n.coursesNoneBody,
            );
          }
          final domains = <String, ({String name, int count})>{};
          var enrolledCount = 0;
          for (final c in courses) {
            if (c.isEnrolled) enrolledCount++;
            final dom = c.domain;
            if (dom != null) {
              final existing = domains[dom.slug];
              domains[dom.slug] = (
                name: dom.name,
                count: (existing?.count ?? 0) + 1,
              );
            }
          }

          final q = _query.trim().toLowerCase();
          final filtered = courses.where((c) {
            if (_enrolledOnly && !c.isEnrolled) return false;
            if (_selectedDomain != 'all' && c.domain?.slug != _selectedDomain) {
              return false;
            }
            if (q.isEmpty) return true;
            return c.title.toLowerCase().contains(q) ||
                c.description.toLowerCase().contains(q) ||
                (c.domain?.name.toLowerCase().contains(q) ?? false) ||
                (c.educationLevel?.name.toLowerCase().contains(q) ?? false);
          }).toList();
          if (filtered.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SearchField(onChanged: _onQuery),
                const SizedBox(height: 10),
                if (domains.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilterChip(
                        label: Text(l10n.coursesTabAll(courses.length)),
                        selected: _selectedDomain == 'all' && !_enrolledOnly,
                        onSelected: (_) => setState(() {
                          _selectedDomain = 'all';
                          _enrolledOnly = false;
                          _page = 0;
                        }),
                      ),
                      if (enrolledCount > 0)
                        FilterChip(
                          label: Text(l10n.coursesTabEnrolled(enrolledCount)),
                          selected: _enrolledOnly,
                          onSelected: (v) => setState(() {
                            _enrolledOnly = v;
                            _page = 0;
                          }),
                        ),
                      for (final entry in domains.entries)
                        FilterChip(
                          label: Text(
                            '${entry.value.name} (${entry.value.count})',
                          ),
                          selected: _selectedDomain == entry.key,
                          onSelected: (_) => setState(() {
                            _selectedDomain = entry.key;
                            _page = 0;
                          }),
                        ),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: l10n.coursesNoneFound(_query.trim()),
                    subtitle: l10n.coursesWhatYouGet,
                  ),
                ),
              ],
            );
          }
          final totalPages =
              (filtered.length + _coursesPerPage - 1) ~/ _coursesPerPage;
          final page = _page.clamp(0, totalPages - 1);
          final start = page * _coursesPerPage;
          final visible = filtered.sublist(
            start,
            (start + _coursesPerPage).clamp(0, filtered.length),
          );
          return CustomScrollView(
            slivers: [
              // Three separate corpora with their own readers, so none of them can
              // be presented as a course card.
              //
              // The names are Bisaas's and they are not interchangeable:
              //   Library  - PDFs/notes as soft form (/library/files)
              //   Books    - the Book Engine: real books with a reader
              //   Syllabus - the exam tree
              //
              // The bottom-nav branch was itself labelled "Library" while
              // routing here, so a user looking for the PDF library found this
              // tab with no way to reach it. The tab is now "Courses" and Library
              // is offered here under its own name.
              //
              // Each tile is gated on the corpus actually having content, so we
              // never ship a tab that can only render an empty reader. See
              // corpus_availability.dart for why both the operator's flag and a
              // real content probe are required.
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
                  child: _CorpusTiles(),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SearchField(onChanged: _onQuery),
                      if (domains.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  label: Text(
                                    l10n.coursesTabAll(courses.length),
                                  ),
                                  selected:
                                      _selectedDomain == 'all' &&
                                      !_enrolledOnly,
                                  onSelected: (_) => setState(() {
                                    _selectedDomain = 'all';
                                    _enrolledOnly = false;
                                    _page = 0;
                                  }),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  label: Text(
                                    l10n.coursesTabEnrolled(enrolledCount),
                                  ),
                                  selected: _enrolledOnly,
                                  onSelected: (v) => setState(() {
                                    _enrolledOnly = v;
                                    _page = 0;
                                  }),
                                ),
                              ),
                              for (final entry in domains.entries)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: FilterChip(
                                    label: Text(
                                      '${entry.value.name} (${entry.value.count})',
                                    ),
                                    selected: _selectedDomain == entry.key,
                                    onSelected: (_) => setState(() {
                                      _selectedDomain = entry.key;
                                      _page = 0;
                                    }),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        l10n.coursesTracksCount(filtered.length),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.coursesWhatYouGet,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final course = visible[i];
                      final color = AppColors
                          .coursePalette[i % AppColors.coursePalette.length];
                      return _CourseCard(
                        course: course,
                        color: color,
                        enrollBusy: _busyIds.contains(course.id),
                        onToggleEnroll: () => _toggleEnroll(course),
                        onOpenSyllabus:
                            course.syllabusVersionPublicId != null &&
                                course.syllabusVersionPublicId!.isNotEmpty
                            ? () => context.push(
                                '/syllabus/${course.syllabusVersionPublicId}',
                              )
                            : null,
                        onTap: () {
                          // Viewing a course means opening its topic catalogue,
                          // not merely rendering the card in the grid.
                          unawaited(
                            ref
                                .read(analyticsProvider)
                                .log(
                                  AnalyticsEvents.courseView,
                                  params: {'course_id': course.id},
                                ),
                          );
                          context.go('/quiz/browse?course=${course.id}');
                        },
                      );
                    },
                    childCount: visible.length,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    mainAxisExtent: 266,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: PageControls(
                  current: page + 1,
                  total: totalPages,
                  onPrev: page > 0 ? () => setState(() => _page--) : null,
                  onNext: page < totalPages - 1
                      ? () => setState(() => _page++)
                      : null,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          );
        },
      ),
    );
  }
}

/// The catalog search box — pure client-side filtering of what the server
/// already sent; nothing is re-fetched.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context)!.coursesSearchHint,
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: theme.colorScheme.outlineVariant,
            width: 0.8,
          ),
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.color,
    required this.onTap,
    required this.enrollBusy,
    required this.onToggleEnroll,
    this.onOpenSyllabus,
  });
  final CourseCatalogEntry course;
  final Color color;
  final VoidCallback onTap;
  final bool enrollBusy;
  final VoidCallback onToggleEnroll;
  final VoidCallback? onOpenSyllabus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: course.isEnrolled
                ? AppColors.brand.withValues(alpha: 0.55)
                : theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
            width: course.isEnrolled ? 1.4 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.menu_book_rounded, size: 17, color: color),
                ),
                const SizedBox(width: 6),
                if (course.domain != null || course.educationLevel != null)
                  Expanded(
                    child: Text(
                      course.educationLevel?.abbreviation ??
                          course.educationLevel?.name ??
                          course.domain!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                Icon(Icons.chevron_right_rounded, size: 18, color: color),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              humanizeName(course.title),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              course.questionsCount > 0
                  ? l10n.coursesCardMeta(
                      course.questionsCount,
                      course.syllabusNodesCount > 0
                          ? l10n.coursesMetaTocNodes(course.syllabusNodesCount)
                          : l10n.coursesMetaChapters(course.categoriesCount),
                    )
                  : (course.description.isNotEmpty ? course.description : ''),
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 32,
                    child: course.isEnrolled
                        ? FilledButton.tonal(
                            onPressed: enrollBusy ? null : onToggleEnroll,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: Text(
                              enrollBusy ? '...' : l10n.coursesEnrolledBadge,
                              style: const TextStyle(fontSize: 11),
                            ),
                          )
                        : OutlinedButton(
                            onPressed: enrollBusy ? null : onToggleEnroll,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: Text(
                              enrollBusy ? '...' : l10n.coursesEnrollButton,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                  ),
                ),
                if (onOpenSyllabus != null) ...[
                  const SizedBox(width: 6),
                  SizedBox(
                    height: 32,
                    child: IconButton.outlined(
                      tooltip: l10n.coursesBookIndexTooltip,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onPressed: onOpenSyllabus,
                      icon: const Icon(Icons.account_tree_rounded, size: 16),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              height: 34,
              child: OutlinedButton(
                onPressed: onTap,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  l10n.coursesBrowseQuestions,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A corpus that has its own reader, so it cannot be presented as a course card.
class _CorpusTile extends StatelessWidget {
  const _CorpusTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.brand),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The three reader corpora, laid out in rows of two and gated on real content.
///
/// Renders nothing at all when every corpus is empty, so the screen does not
/// open on a wall of dead tiles. A corpus that is still probing renders
/// optimistically rather than flickering, because hiding a working feature for
/// the duration of a network call is worse than briefly showing an empty one.
class _CorpusTiles extends ConsumerWidget {
  const _CorpusTiles();

  // Only the routing key is wired here. The visible label is resolved from
  // the ARB in `build` — a const record cannot hold `l10n.commonLibrary`, and
  // an English label in this table would reach a Nepali reader verbatim.
  static const _tiles = <({String code, IconData icon, String route})>[
    (code: 'library', icon: Icons.folder_open_rounded, route: '/library'),
    (code: 'books', icon: Icons.menu_book_rounded, route: '/books'),
    (code: 'syllabus', icon: Icons.account_tree_rounded, route: '/syllabus'),
  ];

  static String _label(String code, AppLocalizations l10n) => switch (code) {
    'library' => l10n.commonLibrary,
    'books' => l10n.booksTitle,
    'syllabus' => l10n.syllabusTitle,
    _ => l10n.commonLibrary,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final offered = <({IconData icon, String label, String route})>[];
    for (final tile in _tiles) {
      // `value` is null while loading; treat that as "still assume offered" so
      // the tile does not appear and vanish on a slow connection.
      final status = ref.watch(corpusStatusProvider(tile.code)).value;
      if (status?.availability == CorpusAvailability.empty) continue;
      offered.add((
        icon: tile.icon,
        label: _label(tile.code, l10n),
        route: tile.route,
      ));
    }

    if (offered.isEmpty) {
      return const SizedBox.shrink();
    }

    final rows = <Widget>[];
    for (var i = 0; i < offered.length; i += 2) {
      final pair = offered.skip(i).take(2).toList();
      rows.add(
        Row(
          children: [
            for (var j = 0; j < pair.length; j++) ...[
              if (j > 0) const SizedBox(width: 12),
              Expanded(
                child: _CorpusTile(
                  icon: pair[j].icon,
                  label: pair[j].label,
                  onTap: () => context.push(pair[j].route),
                ),
              ),
            ],
            // Keep a lone trailing tile at half width instead of stretching it.
            if (pair.length == 1) const Spacer(),
          ],
        ),
      );
      if (i + 2 < offered.length) rows.add(const SizedBox(height: 12));
    }

    return Column(children: rows);
  }
}
