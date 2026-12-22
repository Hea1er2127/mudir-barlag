import 'dart:convert';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart';

import 'curriculum.dart';
import 'passwords.dart';

/// An error sent back to the app as `{"error": code}`.
class ApiException implements Exception {
  ApiException(this.code, [this.status = 400]);
  final String code;
  final int status;
  @override
  String toString() => 'ApiException($code)';
}

class User {
  User(this.id, this.role, this.fullName, this.username, this.classId);
  final String id;
  final String role;
  final String fullName;
  final String username;
  final String? classId;

  bool get isAdmin => role == 'admin';

  Map<String, Object?> toJson() =>
      {'id': id, 'role': role, 'full_name': fullName, 'username': username, 'class_id': classId};

  static User fromRow(Row r) =>
      User(r['id'] as String, r['role'] as String, r['full_name'] as String, r['username'] as String,
          r['class_id'] as String?);
}

final _usernamePattern = RegExp(r'^[a-z0-9._-]{3,32}$');

/// Everything the app can ask the server to do. The rules (who may do what,
/// the exam time window, the timer, shuffling and grading) all live here.
class ExamService {
  ExamService(this.db, {DateTime Function()? clock, Random? random})
      : _clock = clock ?? DateTime.now,
        _random = random ?? Random();

  final Database db;

  /// Addresses phones can use to reach this server, for the QR cards.
  List<String> addresses = const [];

  final DateTime Function() _clock;
  final Random _random;

  int get _now => _clock().toUtc().millisecondsSinceEpoch;

  static String? _iso(Object? ms) =>
      ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms as int, isUtc: true).toIso8601String();

  static int _ms(Object? iso) {
    if (iso is! String) throw ApiException('bad_request');
    return DateTime.parse(iso).toUtc().millisecondsSinceEpoch;
  }

  static String _str(Map<String, dynamic> a, String key) {
    final v = a[key];
    if (v is! String || v.trim().isEmpty) throw ApiException('bad_request');
    return v.trim();
  }

  T _tx<T>(T Function() body) {
    db.execute('BEGIN IMMEDIATE');
    try {
      final r = body();
      db.execute('COMMIT');
      return r;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Runs a write and turns constraint errors into codes the app understands.
  void _write(String sql, [List<Object?> params = const []]) {
    try {
      db.execute(sql, params);
    } on SqliteException catch (e) {
      final m = e.message.toUpperCase();
      if (m.contains('FOREIGN KEY')) throw ApiException('in_use');
      if (m.contains('UNIQUE')) throw ApiException('duplicate');
      rethrow;
    }
  }

  // ------------------------------------------------------------------ auth

  bool needsSetup() => db.select("SELECT 1 FROM users WHERE role = 'admin' LIMIT 1").isEmpty;

  /// Creates the first admin. Only allowed while there is no admin.
  Map<String, Object?> setup(Map<String, dynamic> a) {
    return _tx(() {
      if (!needsSetup()) throw ApiException('already_set_up', 403);
      final id = _createUser('admin', a['full_name'] as String? ?? '', a['username'], a['password'], null);
      return _startSession(id);
    });
  }

  Map<String, Object?> login(Map<String, dynamic> a) {
    final username = (a['username'] as String? ?? '').trim().toLowerCase();
    final rows = db.select('SELECT * FROM users WHERE username = ?', [username]);
    if (rows.isEmpty || !verifyPassword(a['password'] as String? ?? '', rows.first['password_hash'] as String)) {
      throw ApiException('bad_login', 401);
    }
    return _startSession(rows.first['id'] as String);
  }

  /// Sign in with the token on a student's QR card.
  Map<String, Object?> loginQr(Map<String, dynamic> a) {
    final token = a['token'] as String? ?? '';
    final rows = token.isEmpty
        ? null
        : db.select("SELECT id FROM users WHERE qr_token = ? AND role = 'student'", [token]);
    if (rows == null || rows.isEmpty) throw ApiException('bad_qr', 401);
    return _startSession(rows.first['id'] as String);
  }

  /// Name cards for a class. Creates the QR token of students who have none.
  Map<String, Object?> qrCards(Map<String, dynamic> a) {
    final classId = _str(a, 'class_id');
    final only = a['user_id'] as String?;
    return _tx(() {
      final rows = db.select(
          "SELECT id, full_name, username, qr_token FROM users WHERE class_id = ? AND role = 'student' "
          'ORDER BY full_name', [classId]);
      final cards = <Map<String, Object?>>[];
      for (final r in rows) {
        if (only != null && r['id'] != only) continue;
        var token = r['qr_token'] as String?;
        if (token == null) {
          token = randomToken();
          db.execute('UPDATE users SET qr_token = ? WHERE id = ?', [token, r['id']]);
        }
        cards.add({'full_name': r['full_name'], 'username': r['username'], 'token': token});
      }
      return {'addresses': addresses, 'cards': cards};
    });
  }

  /// Makes a lost card stop working. The next print gets a new code.
  void newQr(Map<String, dynamic> a) {
    final id = _str(a, 'id');
    _write('UPDATE users SET qr_token = NULL WHERE id = ?', [id]);
    _write('DELETE FROM sessions WHERE user_id = ?', [id]);
  }

  // ----------------------------------------------------------------- settings

  /// Changes the signed in admin's password and signs out their other devices.
  void changePassword(User me, String token, Map<String, dynamic> a) {
    final hash = db.select('SELECT password_hash FROM users WHERE id = ?', [me.id]).first['password_hash'] as String;
    if (!verifyPassword(a['old_password'] as String? ?? '', hash)) throw ApiException('wrong_password');
    final password = a['new_password'];
    if (password is! String || password.length < 6) throw ApiException('weak_password');
    _tx(() {
      db.execute('UPDATE users SET password_hash = ? WHERE id = ?', [hashPassword(password), me.id]);
      db.execute('DELETE FROM sessions WHERE user_id = ? AND token != ?', [me.id, token]);
    });
  }

  MarkLimits _limits() {
    final rows = db.select("SELECT value FROM settings WHERE key = 'mark_limits'");
    if (rows.isEmpty) return defaultMarkLimits;
    final j = jsonDecode(rows.first['value'] as String) as Map;
    return (five: j['five'] as int, four: j['four'] as int, three: j['three'] as int);
  }

  Map<String, Object?> markLimits() {
    final l = _limits();
    return {'five': l.five, 'four': l.four, 'three': l.three};
  }

  /// Marks are worked out when results are shown, so this applies to past
  /// exams too.
  void saveMarkLimits(Map<String, dynamic> a) {
    final five = a['five'], four = a['four'], three = a['three'];
    if (five is! int || four is! int || three is! int || !(100 >= five && five > four && four > three && three > 0)) {
      throw ApiException('bad_limits');
    }
    _write("INSERT OR REPLACE INTO settings (key, value) VALUES ('mark_limits', ?)",
        [jsonEncode({'five': five, 'four': four, 'three': three})]);
  }

  Map<String, Object?> _startSession(String userId) {
    final token = randomToken();
    db.execute('INSERT INTO sessions (token, user_id, created_at) VALUES (?, ?, ?)', [token, userId, _now]);
    return {'token': token, 'user': userById(userId)!.toJson()};
  }

  User? userForToken(String token) {
    final rows = db.select(
        'SELECT u.* FROM sessions s JOIN users u ON u.id = s.user_id WHERE s.token = ?', [token]);
    return rows.isEmpty ? null : User.fromRow(rows.first);
  }

  User? userById(String id) {
    final rows = db.select('SELECT * FROM users WHERE id = ?', [id]);
    return rows.isEmpty ? null : User.fromRow(rows.first);
  }

  void logout(String token) => db.execute('DELETE FROM sessions WHERE token = ?', [token]);

  String _createUser(String role, String fullName, Object? username, Object? password, String? classId) {
    final u = '${username ?? ''}'.trim().toLowerCase();
    final p = '${password ?? ''}';
    if (!_usernamePattern.hasMatch(u)) throw ApiException('bad_username');
    if (p.length < 6) throw ApiException('short_password');
    if (db.select('SELECT 1 FROM users WHERE username = ?', [u]).isNotEmpty) {
      throw ApiException('username_taken');
    }
    final id = newId();
    _write(
      'INSERT INTO users (id, role, full_name, username, password_hash, class_id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
      [id, role, fullName.trim(), u, hashPassword(p), classId, _now],
    );
    return id;
  }

  // ------------------------------------------------------------------ classes and students

  List<Map<String, Object?>> classes() => db
      .select('''SELECT c.id, c.name, c.grade, c.letter,
                 (SELECT count(*) FROM users u WHERE u.class_id = c.id AND u.role = 'student') AS student_count
               FROM classes c ORDER BY c.grade, c.name''')
      .map((r) => {
            'id': r['id'],
            'name': r['name'],
            'grade': r['grade'],
            'letter': r['letter'],
            'student_count': r['student_count'],
          })
      .toList();

  /// A class is picked, not typed: grade 3 to 12 and a letter A to L.
  void saveClass(Map<String, dynamic> a) {
    final grade = a['grade'], letter = a['letter'];
    if (grade is! int || grade < minGrade || grade > maxGrade || !classLetters.contains(letter)) {
      throw ApiException('bad_class');
    }
    final name = '$grade$letter';
    final id = a['id'] as String?;
    id == null
        ? _write('INSERT INTO classes (id, name, grade, letter, created_at) VALUES (?, ?, ?, ?, ?)',
            [newId(), name, grade, letter, _now])
        : _write('UPDATE classes SET name = ?, grade = ?, letter = ? WHERE id = ?', [name, grade, letter, id]);
  }

  void deleteClass(Map<String, dynamic> a) => _write('DELETE FROM classes WHERE id = ?', [_str(a, 'id')]);

  List<Map<String, Object?>> students(Map<String, dynamic> a) => db
      .select("SELECT * FROM users WHERE class_id = ? AND role = 'student' ORDER BY full_name", [_str(a, 'class_id')])
      .map((r) => User.fromRow(r).toJson())
      .toList();

  /// Returns one result per student: `{username, id}` or `{username, error}`.
  Map<String, Object?> createStudents(Map<String, dynamic> a) {
    final classId = _str(a, 'class_id');
    final results = <Map<String, Object?>>[];
    for (final s in (a['students'] as List? ?? []).cast<Map<String, dynamic>>()) {
      final username = '${s['username'] ?? ''}'.trim().toLowerCase();
      try {
        final id = _createUser('student', '${s['full_name'] ?? ''}', username, s['password'], classId);
        results.add({'username': username, 'id': id});
      } on ApiException catch (e) {
        results.add({'username': username, 'error': e.code});
      }
    }
    return {'results': results};
  }

  void updateStudent(Map<String, dynamic> a) =>
      _write('UPDATE users SET full_name = ? WHERE id = ?', [_str(a, 'full_name'), _str(a, 'id')]);

  void resetPassword(Map<String, dynamic> a) {
    final p = a['password'] as String? ?? '';
    if (p.length < 6) throw ApiException('short_password');
    final id = _str(a, 'id');
    _write('UPDATE users SET password_hash = ? WHERE id = ?', [hashPassword(p), id]);
    _write('DELETE FROM sessions WHERE user_id = ?', [id]);
  }

  void deleteStudent(Map<String, dynamic> a) =>
      _write("DELETE FROM users WHERE id = ? AND role = 'student'", [_str(a, 'id')]);

  // ------------------------------------------------------------------ subjects and questions

  /// The built-in subjects (and any typed in before they were built in).
  List<Map<String, Object?>> subjects() {
    final order = {for (var i = 0; i < builtInSubjects.length; i++) builtInSubjects[i].code: i};
    final list = db.select('SELECT id, name, code FROM subjects').map((r) {
      final i = order[r['code']];
      final b = i == null ? null : builtInSubjects[i];
      return {
        'id': r['id'],
        'name': r['name'],
        'code': r['code'],
        'from_grade': b?.fromGrade ?? minGrade,
        'to_grade': b?.toGrade ?? maxGrade,
      };
    }).toList();
    list.sort((x, y) => (order[x['code']] ?? 999).compareTo(order[y['code']] ?? 999));
    return list;
  }

  static Map<String, Object?> _questionJson(Row r) => {
        'id': r['id'],
        'subject_id': r['subject_id'],
        'topic': r['topic'],
        'type': r['type'],
        'body': r['body'],
        'options': jsonDecode(r['options'] as String),
        'correct': jsonDecode(r['correct'] as String),
        'points': r['points'],
        'grade': r['grade'],
      };

  /// Optionally filtered by subject and grade. Questions without a grade
  /// belong to every grade.
  List<Map<String, Object?>> questions(Map<String, dynamic> a) {
    final where = <String>[];
    final params = <Object?>[];
    if (a['subject_id'] is String) {
      where.add('subject_id = ?');
      params.add(a['subject_id']);
    }
    if (a['grade'] is int) {
      where.add('(grade = ? OR grade IS NULL)');
      params.add(a['grade']);
    }
    final filter = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    return db.select('SELECT * FROM questions $filter ORDER BY grade, created_at', params).map(_questionJson).toList();
  }

  void saveQuestion(Map<String, dynamic> a) {
    final q = (a['question'] as Map).cast<String, dynamic>();
    final type = q['type'];
    final options = (q['options'] as List? ?? []).map((e) => '$e').toList();
    final correct = q['correct'];
    final valid = switch (type) {
      'single' => options.length >= 2 && correct is int && correct >= 0 && correct < options.length,
      'true_false' => correct is bool,
      'short' => correct is List && correct.isNotEmpty,
      _ => false,
    };
    final points = q['points'];
    final grade = q['grade'];
    final gradeOk = grade == null || (grade is int && grade >= minGrade && grade <= maxGrade);
    if (!valid || !gradeOk || points is! num || points <= 0) throw ApiException('bad_question');

    final params = [
      _str(q, 'subject_id'), '${q['topic'] ?? ''}'.trim(), type, _str(q, 'body'),
      jsonEncode(type == 'single' ? options : const []), jsonEncode(correct), points, grade, _now,
    ];
    final id = a['id'] as String? ?? q['id'] as String?;
    if (id == null) {
      _write('''INSERT INTO questions (subject_id, topic, type, body, options, correct, points, grade, updated_at, created_at, id)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''', [...params, _now, newId()]);
    } else {
      _write('''UPDATE questions SET subject_id = ?, topic = ?, type = ?, body = ?, options = ?, correct = ?,
                points = ?, grade = ?, updated_at = ? WHERE id = ?''', [...params, id]);
    }
  }

  void deleteQuestion(Map<String, dynamic> a) => _write('DELETE FROM questions WHERE id = ?', [_str(a, 'id')]);

  // ------------------------------------------------------------------ exams

  List<Map<String, Object?>> exams() {
    final classes = <String, List<Map<String, Object?>>>{};
    for (final r in db.select('SELECT exam_id, class_id FROM exam_classes')) {
      (classes[r['exam_id'] as String] ??= []).add({'class_id': r['class_id']});
    }
    final questions = <String, List<Map<String, Object?>>>{};
    for (final r in db.select('SELECT exam_id, question_id, position FROM exam_questions ORDER BY position')) {
      (questions[r['exam_id'] as String] ??= []).add({'question_id': r['question_id'], 'position': r['position']});
    }
    final subjects = _examSubjects();
    return db.select('SELECT * FROM exams ORDER BY starts_at DESC').map((r) {
      final id = r['id'] as String;
      return {
        'id': id,
        'title': r['title'],
        'subjects': subjects[id] ?? [],
        'starts_at': _iso(r['starts_at']),
        'ends_at': _iso(r['ends_at']),
        'duration_minutes': r['duration_minutes'],
        'shuffle_questions': r['shuffle_questions'] == 1,
        'shuffle_options': r['shuffle_options'] == 1,
        'published': r['published'] == 1,
        'results_released': r['results_released'] == 1,
        'exam_classes': classes[id] ?? [],
        'exam_questions': questions[id] ?? [],
      };
    }).toList();
  }

  /// Subjects of each exam, in the order of its questions.
  Map<String, List<Map<String, Object?>>> _examSubjects() {
    final out = <String, List<Map<String, Object?>>>{};
    final rows = db.select('''SELECT eq.exam_id, s.id, s.code, s.name
        FROM exam_questions eq JOIN questions q ON q.id = eq.question_id JOIN subjects s ON s.id = q.subject_id
        ORDER BY eq.exam_id, eq.position''');
    for (final r in rows) {
      final list = out[r['exam_id'] as String] ??= [];
      if (!list.any((s) => s['id'] == r['id'])) list.add({'id': r['id'], 'code': r['code'], 'name': r['name']});
    }
    return out;
  }

  Map<String, Object?> saveExam(Map<String, dynamic> a) {
    final e = (a['exam'] as Map).cast<String, dynamic>();
    final starts = _ms(e['starts_at']), ends = _ms(e['ends_at']);
    final duration = e['duration_minutes'];
    if (ends <= starts || duration is! int || duration <= 0) throw ApiException('bad_exam');
    bool flag(String k, bool d) => e[k] is bool ? e[k] as bool : d;
    final classIds = (e['class_ids'] as List? ?? []).cast<String>();
    final questionIds = (e['question_ids'] as List? ?? []).cast<String>();
    if (classIds.isEmpty || questionIds.isEmpty) throw ApiException('bad_exam');
    String marks(List<Object?> l) => List.filled(l.length, '?').join(',');
    final grades = db
        .select('SELECT DISTINCT grade FROM classes WHERE id IN (${marks(classIds)}) AND grade IS NOT NULL', classIds);
    if (grades.length > 1) throw ApiException('mixed_grades');
    final first = db.select('SELECT subject_id FROM questions WHERE id = ?', [questionIds.first]);
    if (first.isEmpty) throw ApiException('bad_exam');
    final params = [
      _str(e, 'title'), first.first['subject_id'], starts, ends, duration,
      flag('shuffle_questions', true) ? 1 : 0, flag('shuffle_options', true) ? 1 : 0,
      flag('published', false) ? 1 : 0, flag('results_released', false) ? 1 : 0,
    ];
    return _tx(() {
      var id = e['id'] as String?;
      if (id == null) {
        id = newId();
        _write('''INSERT INTO exams (title, subject_id, starts_at, ends_at, duration_minutes, shuffle_questions,
                  shuffle_options, published, results_released, id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
            [...params, id, _now]);
      } else {
        _write('''UPDATE exams SET title = ?, subject_id = ?, starts_at = ?, ends_at = ?, duration_minutes = ?,
                  shuffle_questions = ?, shuffle_options = ?, published = ?, results_released = ? WHERE id = ?''',
            [...params, id]);
        db.execute('DELETE FROM exam_classes WHERE exam_id = ?', [id]);
        db.execute('DELETE FROM exam_questions WHERE exam_id = ?', [id]);
      }
      for (final c in classIds) {
        _write('INSERT INTO exam_classes (exam_id, class_id) VALUES (?, ?)', [id, c]);
      }
      for (var i = 0; i < questionIds.length; i++) {
        _write('INSERT INTO exam_questions (exam_id, question_id, position) VALUES (?, ?, ?)', [id, questionIds[i], i]);
      }
      return {'id': id};
    });
  }

  void setExamFlag(Map<String, dynamic> a) {
    final column = a['flag'];
    if (column != 'published' && column != 'results_released') throw ApiException('bad_request');
    _write('UPDATE exams SET $column = ? WHERE id = ?', [a['value'] == true ? 1 : 0, _str(a, 'id')]);
  }

  void deleteExam(Map<String, dynamic> a) => _write('DELETE FROM exams WHERE id = ?', [_str(a, 'id')]);

  /// One row per student in the exam's classes, whether they took it or not,
  /// with the score of each subject for those who finished.
  Map<String, Object?> examResults(Map<String, dynamic> a) {
    final examId = _str(a, 'exam_id');
    _closeExpired('exam_id = ?', [examId]);
    final limits = _limits();
    final rows = db.select('''
      SELECT u.id, u.full_name, u.username, c.name AS class_name,
        a.id AS attempt_id, a.submitted_at, a.started_at, a.score, a.max_score, a.question_order
      FROM exam_classes ec
      JOIN users u ON u.class_id = ec.class_id AND u.role = 'student'
      JOIN classes c ON c.id = u.class_id
      LEFT JOIN attempts a ON a.exam_id = ec.exam_id AND a.student_id = u.id
      WHERE ec.exam_id = ?
      ORDER BY c.grade, c.name, u.full_name''', [examId]).map((r) {
      final finished = r['submitted_at'] != null;
      return {
        'student_id': r['id'],
        'attempt_id': finished ? r['attempt_id'] : null,
        'full_name': r['full_name'],
        'username': r['username'],
        'class_name': r['class_name'],
        'status': finished
            ? 'finished'
            : r['attempt_id'] != null
                ? 'in_progress'
                : 'not_started',
        'score': r['score'],
        'max_score': r['max_score'],
        'mark': finished ? markFor(r['score'] as num? ?? 0, r['max_score'] as num? ?? 0, limits) : null,
        'subject_scores':
            finished ? _subjectScores(r['attempt_id'] as String, r['question_order'] as String, limits) : null,
        'started_at': _iso(r['started_at']),
        'submitted_at': _iso(r['submitted_at']),
      };
    }).toList();
    return {'subjects': _examSubjects()[examId] ?? [], 'rows': rows};
  }

  /// {subject id: [score, max score, mark]} of one attempt.
  Map<String, List<num>> _subjectScores(String attemptId, String questionOrder, MarkLimits limits) {
    final got = {
      for (final r in db.select('SELECT question_id, points_awarded FROM answers WHERE attempt_id = ?', [attemptId]))
        r['question_id'] as String: r['points_awarded'] as num? ?? 0
    };
    final out = <String, List<num>>{};
    for (final qid in (jsonDecode(questionOrder) as List).cast<String>()) {
      final q = db.select('SELECT subject_id, points FROM questions WHERE id = ?', [qid]);
      if (q.isEmpty) continue;
      final sum = out[q.first['subject_id'] as String] ??= [0, 0];
      sum[0] += got[qid] ?? 0;
      sum[1] += q.first['points'] as num;
    }
    for (final sum in out.values) {
      sum.add(markFor(sum[0], sum[1], limits));
    }
    return out;
  }

  // ------------------------------------------------------------------ grading

  static String _norm(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  static bool isCorrect(String type, Object? correct, Object? answer) {
    if (answer == null) return false;
    switch (type) {
      case 'single':
        return answer is num && correct is num && answer.toInt() == correct.toInt();
      case 'true_false':
        return answer == correct;
      case 'short':
        return answer is String && correct is List && correct.any((c) => _norm('$c') == _norm(answer));
    }
    return false;
  }

  void _grade(String attemptId) {
    final att = db.select('SELECT * FROM attempts WHERE id = ?', [attemptId]).first;
    final order = (jsonDecode(att['question_order'] as String) as List).cast<String>();
    num score = 0, max = 0;
    for (final qid in order) {
      final q = db.select('SELECT type, correct, points FROM questions WHERE id = ?', [qid]);
      if (q.isEmpty) continue;
      final points = q.first['points'] as num;
      max += points;
      final ans = db.select('SELECT answer FROM answers WHERE attempt_id = ? AND question_id = ?', [attemptId, qid]);
      if (ans.isEmpty) continue;
      final raw = ans.first['answer'] as String?;
      final ok = isCorrect(q.first['type'] as String, jsonDecode(q.first['correct'] as String),
          raw == null ? null : jsonDecode(raw));
      if (ok) score += points;
      db.execute('UPDATE answers SET is_correct = ?, points_awarded = ? WHERE attempt_id = ? AND question_id = ?',
          [ok ? 1 : 0, ok ? points : 0, attemptId, qid]);
    }
    db.execute('UPDATE attempts SET score = ?, max_score = ?, submitted_at = coalesce(submitted_at, min(?, deadline)) '
        'WHERE id = ?', [score, max, _now, attemptId]);
  }

  /// Grades attempts whose time ran out without being sent.
  void _closeExpired(String where, List<Object?> params) {
    final rows = db.select('SELECT id FROM attempts WHERE submitted_at IS NULL AND deadline < ? AND $where',
        [_now, ...params]);
    for (final r in rows) {
      _tx(() => _grade(r['id'] as String));
    }
  }

  // ------------------------------------------------------------------ student

  List<Map<String, Object?>> studentExams(User me) {
    _closeExpired('student_id = ?', [me.id]);
    final now = _now;
    final subjects = _examSubjects();
    return db.select('''
      SELECT e.*,
        (SELECT count(*) FROM exam_questions eq WHERE eq.exam_id = e.id) AS question_count,
        a.id AS attempt_id, a.submitted_at, a.score, a.max_score
      FROM exams e
      JOIN exam_classes ec ON ec.exam_id = e.id AND ec.class_id = ?
      LEFT JOIN attempts a ON a.exam_id = e.id AND a.student_id = ?
      WHERE e.published = 1
      ORDER BY e.starts_at DESC''', [me.classId, me.id]).map((r) {
      final released = r['results_released'] == 1;
      return {
        'exam_id': r['id'],
        'title': r['title'],
        'subjects': subjects[r['id']] ?? [],
        'starts_at': _iso(r['starts_at']),
        'ends_at': _iso(r['ends_at']),
        'duration_minutes': r['duration_minutes'],
        'question_count': r['question_count'],
        'attempt_id': r['attempt_id'],
        'status': r['submitted_at'] != null
            ? 'finished'
            : r['attempt_id'] != null
                ? 'in_progress'
                : now < (r['starts_at'] as int)
                    ? 'upcoming'
                    : now > (r['ends_at'] as int)
                        ? 'missed'
                        : 'available',
        'score': released ? r['score'] : null,
        'max_score': released ? r['max_score'] : null,
        'results_released': released,
      };
    }).toList();
  }

  /// Starts the exam, or resumes it. The questions come back in this
  /// student's order and without the correct answers.
  Map<String, Object?> startAttempt(User me, Map<String, dynamic> a) {
    final examId = _str(a, 'exam_id');
    return _tx(() {
      final exam = db.select('SELECT * FROM exams WHERE id = ? AND published = 1', [examId]);
      if (exam.isEmpty) return {'status': 'not_found'};
      final e = exam.first;
      if (db.select('SELECT 1 FROM exam_classes WHERE exam_id = ? AND class_id = ?', [examId, me.classId]).isEmpty) {
        return {'status': 'not_allowed'};
      }
      final now = _now;
      var att = db.select('SELECT * FROM attempts WHERE exam_id = ? AND student_id = ?', [examId, me.id]);
      if (att.isNotEmpty) {
        if (att.first['submitted_at'] != null) return {'status': 'already_submitted'};
        if ((att.first['deadline'] as int) < now) {
          _grade(att.first['id'] as String);
          return {'status': 'time_over'};
        }
      } else {
        if (now < (e['starts_at'] as int)) return {'status': 'not_started'};
        if (now > (e['ends_at'] as int)) return {'status': 'closed'};
        // Questions of one subject stay together; shuffling is within a subject.
        final bySubject = <String, List<String>>{};
        for (final r in db.select(
            'SELECT eq.question_id, q.subject_id FROM exam_questions eq JOIN questions q ON q.id = eq.question_id '
            'WHERE eq.exam_id = ? ORDER BY eq.position', [examId])) {
          (bySubject[r['subject_id'] as String] ??= []).add(r['question_id'] as String);
        }
        if (e['shuffle_questions'] == 1) {
          for (final list in bySubject.values) {
            list.shuffle(_random);
          }
        }
        final order = bySubject.values.expand((l) => l).toList();
        if (order.isEmpty) return {'status': 'no_questions'};
        final optionOrders = <String, List<int>>{};
        if (e['shuffle_options'] == 1) {
          for (final qid in order) {
            final q = db.select('SELECT type, options FROM questions WHERE id = ?', [qid]).first;
            if (q['type'] != 'single') continue;
            final n = (jsonDecode(q['options'] as String) as List).length;
            optionOrders[qid] = List.generate(n, (i) => i)..shuffle(_random);
          }
        }
        final deadline = min(now + (e['duration_minutes'] as int) * 60000, e['ends_at'] as int);
        db.execute('''INSERT INTO attempts (id, exam_id, student_id, started_at, deadline, question_order, option_orders)
                      VALUES (?, ?, ?, ?, ?, ?, ?)''',
            [newId(), examId, me.id, now, deadline, jsonEncode(order), jsonEncode(optionOrders)]);
        att = db.select('SELECT * FROM attempts WHERE exam_id = ? AND student_id = ?', [examId, me.id]);
      }

      final attempt = att.first;
      final attemptId = attempt['id'] as String;
      final order = (jsonDecode(attempt['question_order'] as String) as List).cast<String>();
      final optionOrders = (jsonDecode(attempt['option_orders'] as String) as Map).cast<String, dynamic>();
      final questions = <Map<String, Object?>>[];
      for (final qid in order) {
        final rows = db.select(
            'SELECT q.*, s.code AS subject_code, s.name AS subject_name FROM questions q '
            'JOIN subjects s ON s.id = q.subject_id WHERE q.id = ?', [qid]);
        if (rows.isEmpty) continue;
        final q = rows.first;
        final options = jsonDecode(q['options'] as String) as List;
        final perm = (optionOrders[qid] as List?)?.cast<int>() ?? List.generate(options.length, (i) => i);
        final ans = db.select('SELECT answer FROM answers WHERE attempt_id = ? AND question_id = ?', [attemptId, qid]);
        questions.add({
          'id': qid,
          'type': q['type'],
          'body': q['body'],
          'points': q['points'],
          'subject_code': q['subject_code'],
          'subject_name': q['subject_name'],
          'options': q['type'] == 'single' ? [for (final i in perm) {'i': i, 'text': options[i]}] : null,
          'answer': ans.isEmpty || ans.first['answer'] == null ? null : jsonDecode(ans.first['answer'] as String),
        });
      }
      return {
        'status': 'ok',
        'attempt_id': attemptId,
        'title': e['title'],
        'deadline': _iso(attempt['deadline']),
        'server_now': _iso(now),
        'questions': questions,
      };
    });
  }

  /// Saves answers `{question id: answer}`. Accepts saves up to 30 seconds
  /// after the deadline to allow for a slow network.
  Map<String, Object?> saveAnswers(User me, Map<String, dynamic> a) {
    final attemptId = _str(a, 'attempt_id');
    return _tx(() {
      final att = db.select('SELECT * FROM attempts WHERE id = ? AND student_id = ?', [attemptId, me.id]);
      if (att.isEmpty) return {'status': 'not_found'};
      if (att.first['submitted_at'] != null) return {'status': 'submitted'};
      if (_now > (att.first['deadline'] as int) + 30000) return {'status': 'time_over'};
      final order = (jsonDecode(att.first['question_order'] as String) as List).cast<String>().toSet();
      final answers = (a['answers'] as Map? ?? {}).cast<String, Object?>();
      answers.forEach((qid, value) {
        if (!order.contains(qid)) return;
        // A picked option is final; only written answers can be edited.
        final q = db.select('SELECT type FROM questions WHERE id = ?', [qid]);
        if (q.isNotEmpty && q.first['type'] != 'short') {
          if (value == null) return;
          final old = db.select('SELECT 1 FROM answers WHERE attempt_id = ? AND question_id = ?', [attemptId, qid]);
          if (old.isNotEmpty) return;
        }
        db.execute('''INSERT INTO answers (attempt_id, question_id, answer, updated_at) VALUES (?, ?, ?, ?)
                      ON CONFLICT (attempt_id, question_id) DO UPDATE SET answer = excluded.answer,
                      updated_at = excluded.updated_at''', [attemptId, qid, jsonEncode(value), _now]);
      });
      return {'status': 'ok'};
    });
  }

  /// Saves any last answers, then finishes and grades the attempt.
  Map<String, Object?> submitAttempt(User me, Map<String, dynamic> a) {
    final attemptId = _str(a, 'attempt_id');
    final att = db.select('SELECT submitted_at FROM attempts WHERE id = ? AND student_id = ?', [attemptId, me.id]);
    if (att.isEmpty) return {'status': 'not_found'};
    if (att.first['submitted_at'] == null) {
      saveAnswers(me, a);
      _tx(() => _grade(attemptId));
    }
    return {'status': 'ok'};
  }

  /// Each question with the student's answer and the correct one. Students see
  /// their own after results are released; admins see any finished attempt.
  Map<String, Object?> attemptReview(User me, Map<String, dynamic> a) {
    final attemptId = _str(a, 'attempt_id');
    final att = db.select('''SELECT a.*, e.title, e.results_released FROM attempts a JOIN exams e ON e.id = a.exam_id
                             WHERE a.id = ?''', [attemptId]);
    if (att.isEmpty || (!me.isAdmin && att.first['student_id'] != me.id)) return {'status': 'not_found'};
    final at = att.first;
    if (at['submitted_at'] == null || (!me.isAdmin && at['results_released'] != 1)) return {'status': 'not_released'};
    final order = (jsonDecode(at['question_order'] as String) as List).cast<String>();
    final questions = <Map<String, Object?>>[];
    for (final qid in order) {
      final q = db.select('SELECT * FROM questions WHERE id = ?', [qid]);
      if (q.isEmpty) continue;
      final ans = db.select('SELECT * FROM answers WHERE attempt_id = ? AND question_id = ?', [attemptId, qid]);
      final raw = ans.isEmpty ? null : ans.first['answer'] as String?;
      questions.add({
        ..._questionJson(q.first),
        'answer': raw == null ? null : jsonDecode(raw),
        'is_correct': ans.isNotEmpty && ans.first['is_correct'] == 1,
        'points_awarded': ans.isEmpty ? 0 : (ans.first['points_awarded'] ?? 0),
      });
    }
    return {
      'status': 'ok',
      'title': at['title'],
      'score': at['score'],
      'max_score': at['max_score'],
      'questions': questions,
    };
  }
}
