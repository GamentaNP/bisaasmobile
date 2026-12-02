import '../entities/course_catalog.dart';

/// Domain-facing catalog contract. The screen never sees Dio or the envelope.
abstract class CoursesRepository {
  Future<List<CourseCatalogEntry>> getCourses();
  Future<void> enrollCourse(String courseId);
  Future<void> unenrollCourse(String courseId);
}
