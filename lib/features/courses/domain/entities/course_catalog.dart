/// One row of the public course catalog published by `GET /quiz/courses`.
///
/// Pure Dart: no Dio, no envelope and no Flutter. The wire shape is parsed by
/// `CourseCatalogDto` in the data layer; the screen only ever sees this.
class CourseCatalogDomain {
  const CourseCatalogDomain({
    required this.id,
    required this.name,
    required this.slug,
    this.icon,
  });

  final int id;
  final String name;
  final String slug;
  final String? icon;
}

class CourseCatalogLevel {
  const CourseCatalogLevel({
    required this.id,
    required this.name,
    this.abbreviation,
  });

  final int id;
  final String name;
  final String? abbreviation;
}

class CourseCatalogEntry {
  const CourseCatalogEntry({
    required this.id,
    required this.title,
    required this.description,
    this.domain,
    this.educationLevel,
    this.categoriesCount = 0,
    this.questionsCount = 0,
    this.syllabusNodesCount = 0,
    this.syllabusVersionPublicId,
    this.isEnrolled = false,
    this.imageUrl,
    this.icon,
  });

  final String id;
  final String title;
  final String description;
  final CourseCatalogDomain? domain;
  final CourseCatalogLevel? educationLevel;
  final int categoriesCount;
  final int questionsCount;
  final int syllabusNodesCount;
  final String? syllabusVersionPublicId;
  final bool isEnrolled;

  /// Catalog logo resolved by the server: uploaded image, then external URL.
  final String? imageUrl;

  /// Font Awesome fallback class (e.g. `fa-graduation-cap`).
  final String? icon;
}
