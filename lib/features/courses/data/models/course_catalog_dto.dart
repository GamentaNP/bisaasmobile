import '../../../../app/localization/l10n.dart';
import '../../domain/entities/course_catalog.dart';

/// Wire row of `GET /quiz/courses`.
///
/// The catalog is a plain array under `data` today; `parsePage` in the data
/// source also tolerates an `items`-shaped envelope without letting an
/// unreadable body become an empty catalog.
class CourseCatalogDto {
  const CourseCatalogDto({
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
  final String? imageUrl;
  final String? icon;

  factory CourseCatalogDto.fromJson(Map<String, dynamic> j) {
    CourseCatalogDomain? domain;
    final domRaw = j['domain'];
    if (domRaw is Map) {
      final dm = Map<String, dynamic>.from(domRaw);
      final did = (dm['id'] as num?)?.toInt();
      final dname = (dm['name'] ?? '').toString().trim();
      final dslug = (dm['slug'] ?? '').toString().trim();
      if (did != null && dname.isNotEmpty) {
        domain = CourseCatalogDomain(
          id: did,
          name: dname,
          slug: dslug.isNotEmpty ? dslug : dname.toLowerCase(),
          icon: dm['icon']?.toString(),
        );
      }
    }

    CourseCatalogLevel? level;
    final lvlRaw = j['education_level'];
    if (lvlRaw is Map) {
      final lm = Map<String, dynamic>.from(lvlRaw);
      final lid = (lm['id'] as num?)?.toInt();
      final lname = (lm['name'] ?? '').toString().trim();
      if (lid != null && lname.isNotEmpty) {
        level = CourseCatalogLevel(
          id: lid,
          name: lname,
          abbreviation: lm['abbreviation']?.toString(),
        );
      }
    }

    return CourseCatalogDto(
      id: (j['id'] ?? '').toString(),
      title: (j['name'] ?? j['title'] ?? appL10n().courses).toString(),
      description: (j['description'] ?? '').toString(),
      domain: domain,
      educationLevel: level,
      categoriesCount: (j['categories_count'] as num?)?.toInt() ?? 0,
      questionsCount: (j['questions_count'] as num?)?.toInt() ?? 0,
      syllabusNodesCount: (j['syllabus_nodes_count'] as num?)?.toInt() ?? 0,
      syllabusVersionPublicId: j['syllabus_version_public_id']?.toString(),
      isEnrolled: j['is_enrolled'] == true,
      imageUrl: (j['image_url'] ?? j['resolved_image_url'])?.toString(),
      icon: j['icon']?.toString(),
    );
  }

  CourseCatalogEntry toDomain() => CourseCatalogEntry(
        id: id,
        title: title,
        description: description,
        domain: domain,
        educationLevel: educationLevel,
        categoriesCount: categoriesCount,
        questionsCount: questionsCount,
        syllabusNodesCount: syllabusNodesCount,
        syllabusVersionPublicId: syllabusVersionPublicId,
        isEnrolled: isEnrolled,
        imageUrl: imageUrl,
        icon: icon,
      );
}
