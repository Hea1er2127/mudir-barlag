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
  SchoolClass({required this.id, required this.name, this.grade, this.letter, this.studentCount = 0});
  final String id;
  final String name;
  final int? grade;
  final String? letter;
  final int studentCount;

  factory SchoolClass.fromJson(Map<String, dynamic> j) => SchoolClass(
        id: j['id'] as String,
        name: j['name'] as String,
        grade: j['grade'] as int?,
        letter: j['letter'] as String?,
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
  Subject({required this.id, required this.name, this.code, this.fromGrade = 3, this.toGrade = 12});
  final String id;
  final String name;

  /// Set for the built-in subjects, which the app translates.
  final String? code;
  final int fromGrade;
  final int toGrade;

  bool taughtIn(int grade) => grade >= fromGrade && grade <= toGrade;

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: j['id'] as String,
        name: j['name'] as String,
        code: j['code'] as String?,
        fromGrade: j['from_grade'] as int? ?? 3,
        toGrade: j['to_grade'] as int? ?? 12,
      );
}

/// The grades and class letters (Turkmen alphabet, A to L) a class is picked from.
const grades = [3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
const classLetters = ['A', 'B', 'Ç', 'D', 'E', 'Ä', 'F', 'G', 'H', 'I', 'J', 'Ž', 'K', 'L'];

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
    this.grade,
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

  /// Null: fits any grade.
  final int? grade;

  factory Question.fromJson(Map<String, dynamic> j) => Question(
        id: j['id'] as String,
        subjectId: j['subject_id'] as String,
        topic: j['topic'] as String? ?? '',
        type: QuestionType.parse(j['type'] as String),
        body: j['body'] as String,
        options: (j['options'] as List? ?? []).map((e) => '$e').toList(),
        correct: j['correct'] as Object,
        points: j['points'] as num? ?? 1,
        grade: j['grade'] as int?,
      );

  Map<String, dynamic> toJson() => {
        'grade': grade,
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
    this.subjects = const [],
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

  /// Worked out by the server from the questions.
  final List<Subject> subjects;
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
      subjects: subjectList(j['subjects']),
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
        'starts_at': startsAt.toUtc().toIso8601String(),
        'ends_at': endsAt.toUtc().toIso8601String(),
        'duration_minutes': durationMinutes,
        'shuffle_questions': shuffleQuestions,
        'shuffle_options': shuffleOptions,
        'published': published,
        'results_released': resultsReleased,
      };
}

List<Subject> subjectList(Object? json) =>
    (json as List? ?? []).cast<Map<String, dynamic>>().map(Subject.fromJson).toList();

/// Score of one subject within an exam.
typedef SubjectScore = ({num score, num max, int mark});

class ResultRow {
  ResultRow({
    required this.fullName,
    required this.username,
    required this.className,
    required this.status,
    this.score,
    this.maxScore,
    this.mark,
    this.subjectScores = const {},
    this.submittedAt,
    this.attemptId,
  });

  /// Only for finished exams.
  final String? attemptId;
  final String fullName;
  final String username;
  final String className;
  final String status;
  final num? score;
  final num? maxScore;

  /// 2 to 5, only for finished exams.
  final int? mark;
  final Map<String, SubjectScore> subjectScores;
  final DateTime? submittedAt;

  double? get percent =>
      (score != null && maxScore != null && maxScore! > 0) ? score! * 100 / maxScore! : null;

  factory ResultRow.fromJson(Map<String, dynamic> j) => ResultRow(
        attemptId: j['attempt_id'] as String?,
        fullName: j['full_name'] as String? ?? '',
        username: j['username'] as String? ?? '',
        className: j['class_name'] as String? ?? '',
        status: j['status'] as String,
        score: j['score'] as num?,
        maxScore: j['max_score'] as num?,
        mark: j['mark'] as int?,
        subjectScores: {
          for (final e in (j['subject_scores'] as Map? ?? {}).entries)
            e.key as String: (score: e.value[0] as num, max: e.value[1] as num, mark: e.value[2] as int)
        },
        submittedAt: j['submitted_at'] == null
            ? null
            : DateTime.parse(j['submitted_at'] as String).toLocal(),
      );
}

class ExamResults {
  ExamResults({required this.subjects, required this.rows});
  final List<Subject> subjects;
  final List<ResultRow> rows;

  factory ExamResults.fromJson(Map<String, dynamic> j) => ExamResults(
        subjects: subjectList(j['subjects']),
        rows: (j['rows'] as List).cast<Map<String, dynamic>>().map(ResultRow.fromJson).toList(),
      );
}

/// Marks of one class (or of everyone) in one subject (or the whole exam).
class ClassStats {
  ClassStats._(this.total, this.marks, this.averagePercent);

  /// Students who should take the exam.
  final int total;

  /// How many of the finished students got each mark, keys 2 to 5.
  final Map<int, int> marks;
  final double? averagePercent;

  int get took => marks.values.fold(0, (a, b) => a + b);
  double? _share(int n) => took == 0 ? null : n * 100 / took;

  /// Hil: share of takers with 4 or 5.
  double? get hil => _share(marks[4]! + marks[5]!);

  /// Ýetişik: share of takers with 3, 4 or 5.
  double? get yetishik => _share(marks[3]! + marks[4]! + marks[5]!);

  factory ClassStats.of(Iterable<ResultRow> rows, {String? subjectId}) {
    final marks = {2: 0, 3: 0, 4: 0, 5: 0};
    var total = 0;
    final percents = <double>[];
    for (final r in rows) {
      total++;
      if (subjectId == null) {
        if (r.mark == null) continue;
        marks[r.mark!] = marks[r.mark!]! + 1;
        percents.add(r.percent ?? 0);
      } else {
        final s = r.subjectScores[subjectId];
        if (s == null) continue;
        marks[s.mark] = marks[s.mark]! + 1;
        percents.add(s.max > 0 ? s.score * 100 / s.max : 0);
      }
    }
    return ClassStats._(
        total, marks, percents.isEmpty ? null : percents.reduce((a, b) => a + b) / percents.length);
  }
}

class StudentExam {
  StudentExam({
    required this.examId,
    required this.title,
    required this.subjects,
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
  final List<Subject> subjects;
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
        subjects: subjectList(j['subjects']),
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
    this.subjectCode,
    this.subjectName = '',
    this.answer,
  });

  final String id;
  final QuestionType type;
  final String body;
  final num points;
  final String? subjectCode;
  final String subjectName;

  /// (original index, text) in the order this student sees them.
  final List<(int, String)> options;
  Object? answer;

  factory ExamQuestion.fromJson(Map<String, dynamic> j) => ExamQuestion(
        id: j['id'] as String,
        type: QuestionType.parse(j['type'] as String),
        body: j['body'] as String,
        points: j['points'] as num? ?? 1,
        subjectCode: j['subject_code'] as String?,
        subjectName: j['subject_name'] as String? ?? '',
        options: (j['options'] as List? ?? [])
            .map((o) => (o['i'] as int, '${o['text']}'))
            .toList(),
        answer: j['answer'],
      );
}

class QrCard {
  QrCard({required this.fullName, required this.username, required this.token});
  final String fullName;
  final String username;
  final String token;

  factory QrCard.fromJson(Map<String, dynamic> j) =>
      QrCard(fullName: j['full_name'] as String, username: j['username'] as String, token: j['token'] as String);
}
