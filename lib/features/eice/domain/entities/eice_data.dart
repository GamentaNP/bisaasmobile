/// A server-published study-planner payload.
///
/// The coach / triage / sprint / weekly endpoints answer a payload whose shape
/// the server owns and evolves. Wrapping it rather than re-parsing it here is
/// deliberate: this entity is the domain's handle on that payload, and it does
/// not invent fields the response did not publish. The derived values below
/// (exam id, day rows, exam name, target date, days remaining) are the only
/// places that know the wire field names, so presentation never has to read the
/// raw map itself.
library;

class EicePayload {
  const EicePayload(this.raw);

  /// The untouched `data` object from the envelope. Presentation renders it
  /// verbatim through `PayloadView`, so no server field is lost on the way.
  final Map<String, dynamic> raw;

  /// `exam_id` is the server's own field on the coach payload. Both spellings
  /// are accepted because the server has published both over time; a string is
  /// parsed rather than guessed at.
  int? get examId {
    final value = raw['exam_id'] ?? raw['examId'] ?? _exam['id'];
    return _intOf(value);
  }

  /// The web planner publishes a combined plan spanning every enrolled course
  /// under `combined_daily_plan`. When that field is present it wins over the
  /// single-exam `daily_plan`, even when it is an empty list: an empty combined
  /// plan is a real answer, not a reason to fall back to stale single-exam rows.
  bool get hasCombinedDailyPlan => raw['combined_daily_plan'] is List;

  /// Up to seven day rows, read only through the published field names.
  List<StudyPlanDay> get dailyPlan {
    final source = hasCombinedDailyPlan
        ? raw['combined_daily_plan']
        : raw['daily_plan'];
    if (source is! List) return const <StudyPlanDay>[];
    return source
        .whereType<Map<String, dynamic>>()
        .map(StudyPlanDay.fromJson)
        .toList(growable: false);
  }

  Map<String, dynamic> get _primaryPlan {
    if (raw['primary_exam'] is Map<String, dynamic>) {
      return raw['primary_exam'] as Map<String, dynamic>;
    }
    final rows = raw['exams'];
    if (rows is List && rows.isNotEmpty && rows.first is Map<String, dynamic>) {
      return rows.first as Map<String, dynamic>;
    }
    return const <String, dynamic>{};
  }

  Map<String, dynamic> get _exam {
    if (raw['exam'] is Map<String, dynamic>) {
      return raw['exam'] as Map<String, dynamic>;
    }
    if (_primaryPlan['exam'] is Map<String, dynamic>) {
      return _primaryPlan['exam'] as Map<String, dynamic>;
    }
    return const <String, dynamic>{};
  }

  /// The server nests exam details under `exam` on the full plan and publishes
  /// `exam_name` directly on the coach payload. Both are its own fields.
  String? get examName => _stringOf(_exam['exam_name'] ?? raw['exam_name']);

  String? get targetDate =>
      _stringOf(_exam['target_date'] ?? raw['target_date']);

  int? get daysRemaining => _intOf(
    raw['days_remaining'] ??
        raw['days_to_exam'] ??
        _primaryPlan['days_remaining'],
  );

  String? get timezoneLabel => _stringOf(
    scientificScheduleMeta?['timezone'] ??
        _multiStrategy['timezone'] ??
        raw['timezone'],
  );

  Map<String, dynamic> get _multiStrategy =>
      raw['multi_course_strategy'] is Map<String, dynamic>
      ? raw['multi_course_strategy'] as Map<String, dynamic>
      : const <String, dynamic>{};

  Map<String, dynamic>? get scientificScheduleMeta =>
      _multiStrategy['scientific_schedule'] is Map<String, dynamic>
      ? _multiStrategy['scientific_schedule'] as Map<String, dynamic>
      : null;

  Map<String, dynamic>? get competitionTarget {
    if (raw['competition_target'] is Map<String, dynamic>) {
      return raw['competition_target'] as Map<String, dynamic>;
    }
    if (_primaryPlan['competition_target'] is Map<String, dynamic>) {
      return _primaryPlan['competition_target'] as Map<String, dynamic>;
    }
    if (_examsList.isNotEmpty &&
        _examsList.first['competition_target'] is Map<String, dynamic>) {
      return _examsList.first['competition_target'] as Map<String, dynamic>;
    }
    return null;
  }

  List<Map<String, dynamic>> get _examsList {
    final rows = raw['exams'];
    if (rows is! List) return const <Map<String, dynamic>>[];
    return rows.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  /// Flattens `{ exam: { id, exam_name, ... }, days_remaining, ... }` entries
  /// from combined plans while leaving already-flat test payloads unchanged.
  List<Map<String, dynamic>> get examSummaries {
    return _examsList
        .map((entry) {
          if (entry['exam'] is Map<String, dynamic>) {
            final examMap = Map<String, dynamic>.from(
              entry['exam'] as Map<String, dynamic>,
            );
            if (entry['days_remaining'] != null &&
                examMap['days_remaining'] == null) {
              examMap['days_remaining'] = entry['days_remaining'];
            }
            return examMap;
          }
          return entry;
        })
        .toList(growable: false);
  }

  List<Map<String, dynamic>> get perExamBudget {
    final rows = _multiStrategy['per_exam_budget'];
    if (rows is! List) return const <Map<String, dynamic>>[];
    return rows.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  List<Map<String, dynamic>> get scientificSchedule {
    final sched = _multiStrategy['scientific_schedule'];
    if (sched is List) {
      return sched.whereType<Map<String, dynamic>>().toList(growable: false);
    }
    if (sched is Map<String, dynamic> && sched['slots'] is List) {
      return (sched['slots'] as List).whereType<Map<String, dynamic>>().toList(
        growable: false,
      );
    }
    return const <Map<String, dynamic>>[];
  }

  List<Map<String, dynamic>> get upcomingAlerts {
    final rows = _multiStrategy['upcoming_alerts'];
    if (rows is! List) return const <Map<String, dynamic>>[];
    return rows.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  List<Map<String, dynamic>> get commitments {
    final rows = _multiStrategy['commitments'];
    if (rows is! List) return const <Map<String, dynamic>>[];
    return rows.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  List<Map<String, dynamic>> get topicOverlaps {
    final rows = _multiStrategy['overlaps'];
    if (rows is! List) return const <Map<String, dynamic>>[];
    return rows.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  Map<String, dynamic>? get diagnostics =>
      raw['diagnostics'] is Map<String, dynamic>
      ? raw['diagnostics'] as Map<String, dynamic>
      : null;

  bool get isBetaFreeEnabled {
    final beta = raw['beta_access'];
    return beta is Map &&
        (beta['is_beta_free'] == true || beta['free_for_beta'] == true);
  }

  /// Readiness verdict, published only by the server.
  String? get readinessVerdict => _stringOf(raw['verdict']);
  int get readinessPercent => _intOf(raw['readiness_percent']) ?? 0;
  int get evidenceCount => _intOf(raw['evidence_count']) ?? 0;
  int get requiredQuestions => _intOf(raw['required_questions']) ?? 0;
  int get remainingQuestions => _intOf(raw['remaining_questions']) ?? 0;
  String get readinessExplanation => _stringOf(raw['explanation']) ?? '';

  List<String> get failedTopics {
    final rows = raw['failed_topics'];
    if (rows is! List) return const <String>[];
    return rows.whereType<String>().toList(growable: false);
  }

  List<ReadinessTopic> get readinessTopics {
    final rows = raw['topics'];
    if (rows is! List) return const <ReadinessTopic>[];
    return rows
        .whereType<Map<String, dynamic>>()
        .map(ReadinessTopic.fromJson)
        .toList(growable: false);
  }
}

/// One server-published topic row of the strict readiness verdict.
class ReadinessTopic {
  const ReadinessTopic({
    required this.name,
    required this.accuracyPercent,
    required this.bktPosterior,
    required this.ciMargin,
    required this.remainingQuestions,
    required this.passed,
    required this.reasons,
  });

  factory ReadinessTopic.fromJson(Map<String, dynamic> json) {
    final reasons = json['reasons'];
    return ReadinessTopic(
      name: _stringOf(json['topic_name']) ?? '',
      accuracyPercent: _intOf(json['accuracy_percent']) ?? 0,
      bktPosterior: (json['bkt_posterior'] as num?)?.toDouble() ?? 0,
      ciMargin: (json['confidence_interval_margin'] as num?)?.toDouble() ?? 0,
      remainingQuestions: _intOf(json['remaining_questions']) ?? 0,
      passed: json['passed'] == true,
      reasons: reasons is List
          ? reasons.whereType<String>().toList(growable: false)
          : const <String>[],
    );
  }

  final String name;
  final int accuracyPercent;
  final double bktPosterior;
  final double ciMargin;
  final int remainingQuestions;
  final bool passed;
  final List<String> reasons;
}

/// One day of the server's plan. The client never computes question counts or
/// rest days — it only presents the values the server published.
class StudyPlanDay {
  const StudyPlanDay({
    required this.date,
    required this.questionCount,
    required this.isRestDay,
    required this.allocations,
  });

  factory StudyPlanDay.fromJson(Map<String, dynamic> json) {
    final rawAllocations = json['allocations'];
    return StudyPlanDay(
      date: _stringOf(json['date']) ?? '',
      // The combined plan rolls several exams up into `total_question_count`;
      // the single-exam plan publishes `question_count`.
      questionCount:
          _intOf(json['question_count'] ?? json['total_question_count']) ?? 0,
      // The merged plan has no top-level flag: a day is a rest day only when
      // every enrolled exam marks it as one.
      isRestDay: _isRestDay(json),
      allocations: rawAllocations is List
          ? rawAllocations
                .whereType<Map<String, dynamic>>()
                .map(StudyPlanAllocation.fromJson)
                .toList(growable: false)
          : const <StudyPlanAllocation>[],
    );
  }

  final String date;
  final int questionCount;
  final bool isRestDay;
  final List<StudyPlanAllocation> allocations;
}

/// One allocation chip inside a day. The combined plan also carries the owning
/// exam/course, so a course name is shown when the server published one.
class StudyPlanAllocation {
  const StudyPlanAllocation({
    required this.title,
    required this.progressPercent,
    required this.categoryName,
    required this.courseName,
  });

  factory StudyPlanAllocation.fromJson(Map<String, dynamic> json) {
    return StudyPlanAllocation(
      title: _stringOf(json['title']) ?? '',
      progressPercent: _intOf(json['progress_percent']) ?? 0,
      categoryName: _stringOf(json['category_name']),
      courseName: _stringOf(json['course_name'] ?? json['exam_name']),
    );
  }

  final String title;
  final int progressPercent;
  final String? categoryName;
  final String? courseName;

  /// The most specific published name wins; nothing is invented when neither
  /// field is present.
  String? get contextName => categoryName ?? courseName;
}

bool _isRestDay(Map<String, dynamic> day) {
  final exams = day['exams'];
  if (exams is List && exams.isNotEmpty) {
    final rows = exams.whereType<Map<String, dynamic>>().toList();
    if (rows.isNotEmpty) {
      return rows.every((exam) => exam['is_rest_day'] == true);
    }
  }
  return day['is_rest_day'] == true || day['is_rest_day'] == 'true';
}

int? _intOf(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value);
  return null;
}

String? _stringOf(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value;
  return null;
}
