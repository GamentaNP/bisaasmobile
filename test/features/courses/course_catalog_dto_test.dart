import 'package:bisaasmobile/features/courses/data/models/course_catalog_dto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the catalog logo and icon from the course payload', () {
    final dto = CourseCatalogDto.fromJson({
      'id': 7,
      'name': 'Civil Engineering',
      'description': 'Core civil engineering course',
      'image_url': 'https://lovemcq.com/storage/quiz/catalog/civil.png',
      'icon': 'fa-graduation-cap',
      'domain': {'id': 1, 'name': 'Engineering', 'slug': 'engineering'},
      'categories_count': 2,
      'questions_count': 10,
      'syllabus_nodes_count': 3,
    });

    expect(dto.imageUrl, 'https://lovemcq.com/storage/quiz/catalog/civil.png');
    expect(dto.icon, 'fa-graduation-cap');
  });

  test('accepts resolved_image_url when image_url is absent', () {
    final dto = CourseCatalogDto.fromJson({
      'id': 8,
      'name': 'Public Administration',
      'description': '',
      'resolved_image_url': 'https://lovemcq.com/storage/quiz/catalog/admin.png',
    });

    expect(dto.imageUrl, 'https://lovemcq.com/storage/quiz/catalog/admin.png');
    expect(dto.icon, isNull);
  });
}
