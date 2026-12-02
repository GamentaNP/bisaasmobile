import 'package:bisaasmobile/features/analytics/data/models/analytics_dto.dart';
import 'package:bisaasmobile/features/courses/data/models/course_catalog_dto.dart';
import 'package:bisaasmobile/features/eice/domain/entities/eice_data.dart';
import 'package:bisaasmobile/shared/widgets/flip_countdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/localized_app.dart';

void main() {
  testWidgets('FlipCountdown and FlipTimerClock render mechanical tiles', (
    tester,
  ) async {
    final fixedNow = DateTime.utc(2026, 12, 1, 10, 0, 0);
    await tester.pumpWidget(
      localizedApp(
        child: Scaffold(
          body: Column(
            children: [
              FlipCountdown(
                targetDate: '2026-12-10T10:00:00Z',
                daysRemaining: 9,
                headerLabel: 'NEC Civil 2026',
                timezoneLabel: 'Asia/Kathmandu',
                now: () => fixedNow,
              ),
              const FlipTimerClock(secondsLeft: 125),
            ],
          ),
        ),
      ),
    );

    expect(find.text('NEC Civil 2026'), findsOneWidget);
    expect(find.text('LOCAL · Asia/Kathmandu'), findsOneWidget);
    expect(find.text('09'), findsOneWidget);
    expect(find.text('02'), findsOneWidget);
    expect(find.text('05'), findsOneWidget);
  });

  test(
    'CourseCatalogDto parses domain, level, syllabus TOC id, and enrollment',
    () {
      final entry = CourseCatalogDto.fromJson(<String, dynamic>{
        'id': 183,
        'name': 'Civil Engineering',
        'description': 'Core track',
        'domain': <String, dynamic>{
          'id': 1,
          'name': 'Engineering',
          'slug': 'engineering',
        },
        'education_level': <String, dynamic>{
          'id': 4,
          'name': 'Bachelor',
          'abbreviation': 'BE',
        },
        'categories_count': 12,
        'questions_count': 2400,
        'syllabus_nodes_count': 48,
        'syllabus_version_public_id': 'syl_eng_1',
        'is_enrolled': true,
      }).toDomain();

      expect(entry.domain?.slug, 'engineering');
      expect(entry.educationLevel?.abbreviation, 'BE');
      expect(entry.questionsCount, 2400);
      expect(entry.syllabusNodesCount, 48);
      expect(entry.syllabusVersionPublicId, 'syl_eng_1');
      expect(entry.isEnrolled, isTrue);
    },
  );

  test('AnalyticsOverviewDto parses optional question types, claim_vs_proof, and beta', () {
    final overview = AnalyticsOverviewDto.fromJson(<String, dynamic>{
      'user_stats': <String, dynamic>{
        'total_attempts': 2,
        'accuracy_percent': 72,
      },
      'category_performance': <dynamic>[],
      'weak_topic_heatmap': <String, dynamic>{
        'summary': <String, dynamic>{'topics_count': 0},
        'topics': <dynamic>[],
      },
      'question_type_performance': <dynamic>[
        <String, dynamic>{
          'question_type': 'numerical_exact',
          'label': 'Numerical Exact',
          'total_answered': 10,
          'correct_answers': 4,
          'accuracy_percent': 40,
          'band': 'weak',
        },
      ],
      'claim_vs_proof': <String, dynamic>{
        'claimed_avg_percent': 90,
        'verified_avg_percent': 35,
        'bluff_gap_percent': 55,
        'flagged_topics_count': 1,
      },
      'beta_access': <String, dynamic>{'free_for_beta': true},
    }).toDomain();

    expect(overview.betaFreeEnabled, isTrue);
    expect(overview.claimVsProof?.bluffGapPercent, 55);
    expect(
      overview.questionTypePerformance.single.questionType,
      'numerical_exact',
    );
  });

  test('EicePayload parses scientific_schedule map slots and multi-course strategy', () {
    final payload = EicePayload(<String, dynamic>{
      'multi_course_strategy': <String, dynamic>{
        'per_exam_budget': <dynamic>[
          <String, dynamic>{
            'exam_name': 'Eng',
            'allocated_questions': 30,
            'allocated_minutes': 75,
          },
        ],
        'scientific_schedule': <String, dynamic>{
          'timezone': 'Asia/Kathmandu',
          'slots': <dynamic>[
            <String, dynamic>{
              'window_local': '06:00 – 07:00',
              'label': 'Before-Work Deep Focus',
              'minutes': 60,
              'questions': 25,
            },
          ],
        },
        'upcoming_alerts': <dynamic>[
          <String, dynamic>{
            'title': 'Cutoff Alert',
            'trigger_local': '21:30',
            'body': 'Lock today',
          },
        ],
        'commitments': <dynamic>[
          <String, dynamic>{
            'local_date': '2026-12-01',
            'target_local_time': '21:30',
            'required_questions': 35,
            'questions_completed': 10,
            'status': 'pending',
          },
        ],
      },
    });

    expect(payload.timezoneLabel, 'Asia/Kathmandu');
    expect(
      payload.scientificSchedule.single['label'],
      'Before-Work Deep Focus',
    );
    expect(payload.perExamBudget.single['allocated_questions'], 30);
    expect(payload.upcomingAlerts.single['trigger_local'], '21:30');
    expect(payload.commitments.single['required_questions'], 35);
  });

  test('EicePayload unwraps primary_exam, exams entries, and exam days_remaining from combined plans', () {
    final payload = EicePayload(<String, dynamic>{
      'primary_exam': <String, dynamic>{
        'exam': <String, dynamic>{
          'id': 42,
          'exam_name': 'NEC Civil 2026',
          'target_date': '2027-03-01',
          'course_id': 183,
          'daily_question_goal': 45,
          'daily_minutes': 120,
        },
        'days_remaining': 90,
        'competition_target': <String, dynamic>{
          'vacant_posts': 50,
          'estimated_applicants': 10000,
          'recommended_accuracy_target': 90,
        },
      },
      'exams': <dynamic>[
        <String, dynamic>{
          'exam': <String, dynamic>{
            'id': 42,
            'exam_name': 'NEC Civil 2026',
            'target_date': '2027-03-01',
            'course_id': 183,
          },
          'days_remaining': 90,
        },
      ],
    });

    expect(payload.examId, 42);
    expect(payload.examName, 'NEC Civil 2026');
    expect(payload.targetDate, '2027-03-01');
    expect(payload.daysRemaining, 90);
    expect(payload.competitionTarget?['vacant_posts'], 50);
    expect(payload.examSummaries.single['id'], 42);
    expect(payload.examSummaries.single['exam_name'], 'NEC Civil 2026');
  });
}
