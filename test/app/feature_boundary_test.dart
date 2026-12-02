import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Enforces the architecture rule that one feature never imports a sibling
/// feature directly.
///
/// The root `AGENTS.md` says it plainly — "features/ never import each other
/// directly — communicate via Riverpod providers or router" — but a rule in a
/// markdown file is not a rule in CI. This is the cheap, dependency-free source
/// scan that makes it one. It is modelled on `router_reachability_test.dart`:
/// reading source is enough, so no Dio client, secure storage or widget pump is
/// needed, and it fails loudly in CI the moment the boundary is crossed.
///
/// The composition root (`lib/app/feature_bridges.dart` and `providers.dart`)
/// and `lib/shared/` are the escape hatches: importing either is allowed, and
/// deliberately not checked here. Every layer of a feature is scanned, and both
/// relative and `package:bisaasmobile/features/...` imports are resolved.
void main() {
  late Directory libDir;
  late List<File> featureFiles;

  /// Documented exceptions. Keep this empty: every case found so far was
  /// resolvable through an app-level provider seam or a shared UI façade.
  /// An entry here must name the file and say what redesign it is waiting on.
  const allowlist = <String>{};

  /// Resolve a relative import target against the importing file, mirroring
  /// `router_reachability_test.dart` so both scans agree on paths (Windows
  /// separators included).
  String resolve(String importerPath, String target) {
    var base = File(importerPath).parent;
    for (final segment in target.split('/')) {
      if (segment == '..') {
        base = base.parent;
      } else if (segment != '.') {
        base = Directory('${base.path}/$segment');
      }
    }
    return base.path.replaceAll('\\', '/');
  }

  /// The first path segment after `/features/`, or `null` for app/core/shared.
  String? featureOf(String normalizedPath) {
    const marker = '/features/';
    final i = normalizedPath.indexOf(marker);
    if (i < 0) return null;
    final rest = normalizedPath.substring(i + marker.length);
    if (rest.isEmpty) return null;
    return rest.split('/').first;
  }

  /// Direct cross-feature imports in one source file.
  List<String> violationsIn(String importerPath, String source) {
    final from = featureOf(importerPath.replaceAll('\\', '/'));
    if (from == null) return const [];

    final found = <String>[];
    for (final m in RegExp(
      r"^import\s+'([^']+)'",
      multiLine: true,
    ).allMatches(source)) {
      final target = m.group(1)!;
      if (target.startsWith('dart:')) continue;
      final String resolved;
      if (target.startsWith('package:bisaasmobile/')) {
        // Resolve the package form to its source path. Previously this was
        // skipped, so a cross-feature import written as `package:` passed CI.
        resolved = 'lib/${target.substring('package:bisaasmobile/'.length)}';
      } else if (target.startsWith('package:')) {
        continue;
      } else {
        resolved = resolve(importerPath, target);
      }
      final to = featureOf(resolved);
      if (to == null || to == from) continue;
      final entry =
          '${importerPath.replaceAll('\\', '/')}: $target  ($from -> $to)';
      if (allowlist.contains(entry)) continue;
      found.add(entry);
    }
    return found;
  }

  setUpAll(() {
    libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue, reason: 'run from the package root');

    featureFiles = <File>[];
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll('\\', '/');
      if (!path.startsWith('lib/features/')) continue;
      if (path.endsWith('.g.dart') || path.endsWith('.freezed.dart')) continue;
      featureFiles.add(entity);
    }
  });

  test('the scan actually inspects all feature layers', () {
    // Guard against a broken path filter: an empty file list would make the
    // boundary test below vacuously pass.
    expect(
      featureFiles.length,
      greaterThan(300),
      reason: 'only found ${featureFiles.length} feature files',
    );
  });

  test('the detector flags a sibling import but not a safe one', () {
    // Same guard from the other direction: prove the regex and path maths
    // really find a cross-feature import rather than just reporting nothing.
    const importer = 'lib/features/home/presentation/screens/home_screen.dart';
    expect(
      violationsIn(
        importer,
        "import '../../../quiz/presentation/screens/quiz_result_screen.dart';\n",
      ),
      isNotEmpty,
    );
    expect(
      violationsIn(
        importer,
        "import '../../domain/entities/dashboard_data.dart';\n"
        "import '../../../../shared/widgets/glassmorphic_card.dart';\n"
        "import '../../../../app/feature_bridges.dart';\n",
      ),
      isEmpty,
    );
  });

  test('a package-form cross-feature import is reported', () {
    expect(
      violationsIn(
        'lib/features/practice/presentation/screens/practice_session_screen.dart',
        "import 'package:bisaasmobile/features/quiz/data/datasources/x.dart';\n",
      ),
      isNotEmpty,
    );
  });

  test('no feature file imports another feature directly', () {
    final offenders = <String>[];
    for (final file in featureFiles) {
      offenders.addAll(violationsIn(file.path, file.readAsStringSync()));
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'A feature must not import a sibling feature directly. '
          'Expose the signal through lib/app/providers.dart (or the app-level '
          'feature_bridges.dart seam), route through go_router, or move '
          'genuinely shared UI into lib/shared/widgets/ instead:\n'
          '${offenders.join('\n')}',
    );
  });
}
