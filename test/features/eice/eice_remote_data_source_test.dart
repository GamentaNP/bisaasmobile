import 'package:bisaasmobile/core/network/api_failure.dart';
import 'package:bisaasmobile/features/eice/data/eice_remote_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDio extends Mock implements Dio {}

/// The study-planner routes are `->whereNumber('exam')`.
///
/// The client used to call `study-planner/{exam}/coach` with the literal string
/// 'psc-civil', which never matched a route and so 404'd at the routing layer on
/// every call. Confirmed against the running backend:
///   GET /quiz/coach                    -> 401  (route resolves)
///   GET /quiz/study-planner/1/coach    -> 401  (numeric id resolves)
///   GET /quiz/study-planner/psc-civil/coach -> 404  (no such route)
///
/// These tests pin the request paths so that shape cannot regress silently.
void main() {
  late _MockDio dio;
  late EiceRemoteDataSource src;

  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  setUp(() {
    dio = _MockDio();
    src = EiceRemoteDataSource(dio);
  });

  Response<Map<String, dynamic>> body(Object? data) =>
      Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/'),
        statusCode: 200,
        data: <String, dynamic>{'success': true, 'data': data},
      );

  test('getCombinedStudyPlan uses the merged all-courses route', () async {
    when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
      (_) async => body({'combined_daily_plan': <Map<String, dynamic>>[]}),
    );

    final res = await src.getCombinedStudyPlan();

    verify(() => dio.get<Map<String, dynamic>>('/quiz/study-planner/combined'))
        .called(1);
    expect(res, isNotNull);
    expect(res?['combined_daily_plan'], isA<List<Map<String, dynamic>>>());
  });

  test('getReadiness uses the numeric exam segment', () async {
    when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
      (_) async => body({'verdict': 'insufficient_evidence'}),
    );

    final res = await src.getReadiness(12);

    verify(
      () => dio.get<Map<String, dynamic>>('/quiz/study-planner/12/readiness'),
    ).called(1);
    expect(res?['verdict'], 'insufficient_evidence');
  });

  test('getCoach takes NO exam segment', () async {
    when(() => dio.get<Map<String, dynamic>>(any()))
        .thenAnswer((_) async => body({'exam_id': 7}));

    final res = await src.getCoach();

    verify(() => dio.get<Map<String, dynamic>>('/quiz/coach')).called(1);
    expect(res?['exam_id'], 7);
  });

  test('getTriage sends the numeric exam id, not a slug', () async {
    when(() => dio.get<Map<String, dynamic>>(any()))
        .thenAnswer((_) async => body({'mode': 'cover'}));

    await src.getTriage(42);

    verify(() => dio.get<Map<String, dynamic>>('/quiz/study-planner/42/triage'))
        .called(1);
  });

  test('sprint and weekly use their top-level routes', () async {
    when(() => dio.get<Map<String, dynamic>>(any()))
        .thenAnswer((_) async => body(<String, dynamic>{}));

    await src.getSprint();
    await src.getWeekly();

    verify(() => dio.get<Map<String, dynamic>>('/quiz/sprint')).called(1);
    verify(() => dio.get<Map<String, dynamic>>('/quiz/reports/weekly'))
        .called(1);
  });

  test('getSprint unwraps an items list', () async {
    when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
      (_) async => body({
        'items': [
          {'question_id': 1},
        ],
      }),
    );

    final items = await src.getSprint();
    expect(items, hasLength(1));
  });

  test('getSprint tolerates a bare list payload', () async {
    when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
      (_) async => body([
        {'question_id': 9},
      ]),
    );
    expect(await src.getSprint(), hasLength(1));
  });

  group('the four previously unused EICE routes', () {
    test('getStudyPlan uses the numeric exam segment', () async {
      when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
        (_) async => body({
          'mode': 'triage',
          'readiness': {'score': 70},
        }),
      );

      final plan = await src.getStudyPlan(7);

      verify(() => dio.get<Map<String, dynamic>>('/quiz/study-planner/7'))
          .called(1);
      expect(plan?['mode'], 'triage');
    });

    test('getTopicPattern uses the numeric topic segment', () async {
      when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
        (_) async => body({'topic_id': 12, 'has_data': true}),
      );

      final pattern = await src.getTopicPattern(12);

      verify(() => dio.get<Map<String, dynamic>>('/quiz/topics/12/pattern'))
          .called(1);
      expect(pattern?['topic_id'], 12);
    });

    test('getCoursePatterns uses the numeric course segment', () async {
      when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
        (_) async => body({
          'course_id': 3,
          'total_topics': 1,
          'topics': [
            {'topic_id': 12},
          ],
        }),
      );

      final patterns = await src.getCoursePatterns(3);

      verify(() => dio.get<Map<String, dynamic>>('/quiz/courses/3/patterns'))
          .called(1);
      expect(patterns?['total_topics'], 1);
    });

    test('getWeeklyHistory reads the bare list payload', () async {
      when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
        (_) async => body([
          {'report_id': 1, 'report_week': '2026-11-16'},
          {'report_id': 2, 'report_week': '2026-11-09'},
        ]),
      );

      final history = await src.getWeeklyHistory();

      verify(
        () => dio.get<Map<String, dynamic>>('/quiz/reports/weekly/history'),
      ).called(1);
      expect(history.map((r) => r['report_id']), [1, 2]);
    });

    test('a genuinely empty history is an empty list', () async {
      when(() => dio.get<Map<String, dynamic>>(any()))
          .thenAnswer((_) async => body([]));

      expect(await src.getWeeklyHistory(), isEmpty);
    });

    test(
      'a broken history payload throws instead of rendering as no reports',
      () async {
        when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
          (_) async => body({'items': []}),
        );

        await expectLater(
          src.getWeeklyHistory(),
          throwsA(isA<ContractViolation>()),
        );
      },
    );

    test('a malformed row throws instead of being silently dropped', () async {
      when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
        (_) async => body([
          {'report_id': 1},
          'not-a-report',
        ]),
      );

      await expectLater(
        src.getWeeklyHistory(),
        throwsA(isA<ContractViolation>()),
      );
    });
  });

  test(
    'a broken sprint payload throws instead of rendering as no cards',
    () async {
      when(() => dio.get<Map<String, dynamic>>(any())).thenAnswer(
        (_) async => body('not-a-sprint'),
      );

      await expectLater(src.getSprint(), throwsA(isA<ContractViolation>()));
    },
  );

  test('a failure propagates rather than looking like an empty account', () async {
    when(() => dio.get<Map<String, dynamic>>(any())).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/quiz/coach'),
        response: Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: '/quiz/coach'),
          statusCode: 404,
        ),
      ),
    );

    // Before this data source stopped swallowing, this returned null and the UI
    // rendered "no study plan" for a dead endpoint.
    await expectLater(src.getCoach(), throwsA(isA<DioException>()));
  });

  test('updateExam PATCHes the numeric exam id', () async {
    when(
      () => dio.patch<Map<String, dynamic>>(
        any(),
        data: any(named: 'data'),
        options: any(named: 'options'),
      ),
    ).thenAnswer((_) async => body({'exam_id': 12}));

    final res = await src.updateExam(12, {'name': 'Updated'});

    verify(
      () => dio.patch<Map<String, dynamic>>(
        '/quiz/study-planner/exams/12',
        data: {'name': 'Updated'},
        options: any(named: 'options'),
      ),
    ).called(1);
    expect(res?['exam_id'], 12);
  });

  test('deleteExam DELETEs the numeric exam id', () async {
    when(
      () => dio.delete<Map<String, dynamic>>(
        any(),
        options: any(named: 'options'),
      ),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/'),
        statusCode: 204,
      ),
    );

    await src.deleteExam(12);

    verify(
      () => dio.delete<Map<String, dynamic>>(
        '/quiz/study-planner/exams/12',
        options: any(named: 'options'),
      ),
    ).called(1);
  });
}
