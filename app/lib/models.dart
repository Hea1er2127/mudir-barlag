class AppUser {
  AppUser({required this.id, required this.role, required this.fullName, required this.username, this.classId});
  final String id;

  /// admin or student
  final String role;
  final String fullName;
  final String username;
  final String? classId;

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        role: j['role'] as String,
        fullName: j['full_name'] as String? ?? '',
        username: j['username'] as String? ?? '',
        classId: j['class_id'] as String?,
      );
}

class SchoolClass {
  SchoolClass({required this.id, required this.name, this.studentCount = 0});
  final String id;
  final String name;
  final int studentCount;

  factory SchoolClass.fromJson(Map<String, dynamic> j) => SchoolClass(
        id: j['id'] as String,
        name: j['name'] as String,
        studentCount: j['student_count'] as int? ?? 0,
      );
}

class Student {
  Student({required this.id, required this.fullName, required this.username, this.classId});
  final String id;
  final String fullName;
  final String username;
  final String? classId;

  factory Student.fromJson(Map<String, dynamic> j) => Student(
        id: j['id'] as String,
        fullName: j['full_name'] as String? ?? '',
        username: j['username'] as String? ?? '',
        classId: j['class_id'] as String?,
      );
}

class Subject {
  Subject({required this.id, required this.name});
  final String id;
  final String name;

  factory Subject.fromJson(Map<String, dynamic> j) =>
      Subject(id: j['id'] as String, name: j['name'] as String);
}

enum QuestionType {
  single('single'),
  trueFalse('true_false'),
  short('short');

  const QuestionType(this.value);
  final String value;

  static QuestionType parse(String v) => values.firstWhere((t) => t.value == v);
}

class Question {
  Question({
    this.id,
    required this.subjectId,
    this.topic = '',
    required this.type,
    required this.body,
    this.options = const [],
    required this.correct,
    this.points = 1,
  });

  final String? id;
  final String subjectId;
  final String topic;
  final QuestionType type;
  final String body;
  final List<String> options;

  /// single: int index; trueFalse: bool; short: list of accepted answers.
  final Object correct;
  final num points;

  factory Question.fromJson(Map<String, dynamic> j) => Question(
        id: j['id'] as String,
        subjectId: j['subject_id'] as String,
        topic: j['topic'] as String? ?? '',
        type: QuestionType.parse(j['type'] as String),
        body: j['body'] as String,
        options: (j['options'] as List? ?? []).map((e) => '$e').toList(),
        correct: j['correct'] as Object,
        points: j['points'] as num? ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'subject_id': subjectId,
        'topic': topic,
        'type': type.value,
        'body': body,
        'options': options,
        'correct': correct,
        'points': points,
      };
}

class Exam {
  Exam({
    this.id,
    required this.title,
    required this.subjectId,
    required this.startsAt,
    required this.endsAt,
    required this.durationMinutes,
    this.shuffleQuestions = true,
    this.shuffleOptions = true,
    this.published = false,
    this.resultsReleased = false,
    this.classIds = const [],
    this.questionIds = const [],
  });

  final String? id;
  final String title;
  final String subjectId;
  final DateTime startsAt;
  final DateTime endsAt;
  final int durationMinutes;
  final bool shuffleQuestions;
  final bool shuffleOptions;
  final bool published;
  final bool resultsReleased;
  final List<String> classIds;
  final List<String> questionIds;

  factory Exam.fromJson(Map<String, dynamic> j) {
    final eq = (j['exam_questions'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
    return Exam(
      id: j['id'] as String,
      title: j['title'] as String,
      subjectId: j['subject_id'] as String,
      startsAt: DateTime.parse(j['starts_at'] as String).toLocal(),
      endsAt: DateTime.parse(j['ends_at'] as String).toLocal(),
      durationMinutes: j['duration_minutes'] as int,
      shuffleQuestions: j['shuffle_questions'] as bool? ?? true,
      shuffleOptions: j['shuffle_options'] as bool? ?? true,
      published: j['published'] as bool? ?? false,
      resultsReleased: j['results_released'] as bool? ?? false,
      classIds: (j['exam_classes'] as List? ?? []).map((e) => e['class_id'] as String).toList(),
      questionIds: eq.map((e) => e['question_id'] as String).toList(),
    );
  }

  Map<String, dynamic> toRow() => {
        'title': title,
        'subject_id': subjectId,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'ends_at': endsAt.toUtc().toIso8601String(),
        'duration_minutes': durationMinutes,
        'shuffle_questions': shuffleQuestions,
        'shuffle_options': shuffleOptions,
        'published': published,
        'results_released': resultsReleased,
      };
}

class ResultRow {
  ResultRow({
    required this.fullName,
    required this.username,
    required this.className,
    required this.status,
    this.score,
    this.maxScore,
    this.submittedAt,
  });

  final String fullName;
  final String username;
  final String className;
  final String status;
  final num? score;
  final num? maxScore;
  final DateTime? submittedAt;

  double? get percent =>
      (score != null && maxScore != null && maxScore! > 0) ? score! * 100 / maxScore! : null;

  factory ResultRow.fromJson(Map<String, dynamic> j) => ResultRow(
        fullName: j['full_name'] as String? ?? '',
        username: j['username'] as String? ?? '',
        className: j['class_name'] as String? ?? '',
        status: j['status'] as String,
        score: j['score'] as num?,
        maxScore: j['max_score'] as num?,
        submittedAt: j['submitted_at'] == null
            ? null
            : DateTime.parse(j['submitted_at'] as String).toLocal(),
      );
}

class StudentExam {
  StudentExam({
    required this.examId,
    required this.title,
    required this.subject,
    required this.startsAt,
    required this.endsAt,
    required this.durationMinutes,
    required this.questionCount,
    required this.status,
    this.attemptId,
    this.score,
    this.maxScore,
    required this.resultsReleased,
  });

  final String examId;
  final String title;
  final String subject;
  final DateTime startsAt;
  final DateTime endsAt;
  final int durationMinutes;
  final int questionCount;

  /// upcoming, available, in_progress, finished, missed
  final String status;
  final String? attemptId;
  final num? score;
  final num? maxScore;
  final bool resultsReleased;

  factory StudentExam.fromJson(Map<String, dynamic> j) => StudentExam(
        examId: j['exam_id'] as String,
        title: j['title'] as String,
        subject: j['subject'] as String? ?? '',
        startsAt: DateTime.parse(j['starts_at'] as String).toLocal(),
        endsAt: DateTime.parse(j['ends_at'] as String).toLocal(),
        durationMinutes: j['duration_minutes'] as int,
        questionCount: j['question_count'] as int? ?? 0,
        status: j['status'] as String,
        attemptId: j['attempt_id'] as String?,
        score: j['score'] as num?,
        maxScore: j['max_score'] as num?,
        resultsReleased: j['results_released'] as bool? ?? false,
      );
}

/// A question as the student sees it: no correct answer.
class ExamQuestion {
  ExamQuestion({
    required this.id,
    required this.type,
    required this.body,
    required this.points,
    required this.options,
    this.answer,
  });

  final String id;
  final QuestionType type;
  final String body;
  final num points;

  /// (original index, text) in the order this student sees them.
  final List<(int, String)> options;
  Object? answer;

  factory ExamQuestion.fromJson(Map<String, dynamic> j) => ExamQuestion(
        id: j['id'] as String,
        type: QuestionType.parse(j['type'] as String),
        body: j['body'] as String,
        points: j['points'] as num? ?? 1,
        options: (j['options'] as List? ?? [])
            .map((o) => (o['i'] as int, '${o['text']}'))
            .toList(),
        answer: j['answer'],
      );
}
