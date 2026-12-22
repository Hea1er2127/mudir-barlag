import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'curriculum.dart';
import 'passwords.dart';
import 'seed/all.dart';
import 'seed/seed.dart';

/// Opens (and creates on first run) the exam database.
///
/// [seedQuestions] adds the ready-made question bank when the database is new
/// or upgraded. It is done once, so questions a teacher deletes stay deleted.
Database openExamDatabase(String path, {bool seedQuestions = true}) {
  final db = path == ':memory:' ? sqlite3.openInMemory() : sqlite3.open(path);
  db.execute('PRAGMA foreign_keys = ON;');
  db.execute('PRAGMA journal_mode = WAL;');
  db.execute('PRAGMA busy_timeout = 5000;');
  _migrate(db, seedQuestions);
  return db;
}

void _migrate(Database db, bool seedQuestions) {
  final version = db.select('PRAGMA user_version').first.columnAt(0) as int;
  if (version < 1) {
    db.execute(schemaV1ForTest);
    db.execute('PRAGMA user_version = 1;');
  }
  if (version < 2) {
    db.execute('BEGIN');
    try {
      db.execute(_schemaV2);
      _fillClassParts(db);
      _addSubjects(db);
      if (seedQuestions) _addQuestions(db);
      db.execute('PRAGMA user_version = 2;');
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }
  if (version < 3) {
    // School-wide choices made by the admin, such as the mark limits.
    db.execute('CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);');
    db.execute('PRAGMA user_version = 3;');
  }
}

const _schemaV2 = '''
ALTER TABLE classes ADD COLUMN grade INTEGER;
ALTER TABLE classes ADD COLUMN letter TEXT;
ALTER TABLE subjects ADD COLUMN code TEXT;
CREATE UNIQUE INDEX subjects_code ON subjects (code);
-- NULL grade: the question can be used in any grade.
ALTER TABLE questions ADD COLUMN grade INTEGER;
ALTER TABLE users ADD COLUMN qr_token TEXT;
CREATE UNIQUE INDEX users_qr ON users (qr_token);
''';

/// Splits names such as "9A" that were typed before classes were picked.
void _fillClassParts(Database db) {
  final pattern = RegExp(r'^\s*(\d{1,2})\s*[-«"]?\s*(\S)\s*["»]?\s*$');
  for (final r in db.select('SELECT id, name FROM classes')) {
    final m = pattern.firstMatch(r['name'] as String);
    if (m == null) continue;
    final grade = int.parse(m.group(1)!);
    final letter = m.group(2)!.toUpperCase();
    if (grade >= minGrade && grade <= maxGrade && classLetters.contains(letter)) {
      db.execute('UPDATE classes SET grade = ?, letter = ? WHERE id = ?', [grade, letter, r['id']]);
    }
  }
}

void _addSubjects(Database db) {
  final now = DateTime.now().toUtc().millisecondsSinceEpoch;
  for (final s in builtInSubjects) {
    // A subject typed by hand with the same name becomes the built-in one.
    final same = db.select('SELECT id FROM subjects WHERE name = ?', [s.name]);
    if (same.isNotEmpty) {
      db.execute('UPDATE subjects SET code = ? WHERE id = ?', [s.code, same.first['id']]);
    } else {
      db.execute('INSERT INTO subjects (id, name, code, created_at) VALUES (?, ?, ?, ?)', [newId(), s.name, s.code, now]);
    }
  }
}

void _addQuestions(Database db) {
  final now = DateTime.now().toUtc().millisecondsSinceEpoch;
  final insert = db.prepare('INSERT INTO questions (id, subject_id, topic, type, body, options, correct, points, '
      'grade, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?)');
  var n = 0;
  seedTexts.forEach((code, text) {
    final subjectId = db.select('SELECT id FROM subjects WHERE code = ?', [code]).first['id'];
    for (final q in parseSeed(text)) {
      n++;
      insert.execute([
        newId(), subjectId, '', q.type, q.body, jsonEncode(q.options), jsonEncode(q.correct), q.grade,
        now + n, now,
      ]);
    }
  });
  insert.close();
}

// Times are milliseconds since 1970 (UTC). JSON columns hold JSON text.
/// The first version's tables; public so the upgrade can be tested.
const schemaV1ForTest = '''
CREATE TABLE classes (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL
);

CREATE TABLE users (
  id TEXT PRIMARY KEY,
  role TEXT NOT NULL CHECK (role IN ('admin', 'student')),
  full_name TEXT NOT NULL DEFAULT '',
  username TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  class_id TEXT REFERENCES classes (id) ON DELETE SET NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE sessions (
  token TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL
);

CREATE TABLE subjects (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL
);

-- type: single     options = ["A","B",...], correct = index of the right option
--       true_false options = [],           correct = true | false
--       short      options = [],           correct = ["accepted", "answers"]
CREATE TABLE questions (
  id TEXT PRIMARY KEY,
  subject_id TEXT NOT NULL REFERENCES subjects (id) ON DELETE CASCADE,
  topic TEXT NOT NULL DEFAULT '',
  type TEXT NOT NULL CHECK (type IN ('single', 'true_false', 'short')),
  body TEXT NOT NULL,
  options TEXT NOT NULL DEFAULT '[]',
  correct TEXT NOT NULL,
  points REAL NOT NULL DEFAULT 1 CHECK (points > 0),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE INDEX questions_subject ON questions (subject_id);

CREATE TABLE exams (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  subject_id TEXT NOT NULL REFERENCES subjects (id) ON DELETE RESTRICT,
  starts_at INTEGER NOT NULL,
  ends_at INTEGER NOT NULL,
  duration_minutes INTEGER NOT NULL CHECK (duration_minutes > 0),
  shuffle_questions INTEGER NOT NULL DEFAULT 1,
  shuffle_options INTEGER NOT NULL DEFAULT 1,
  published INTEGER NOT NULL DEFAULT 0,
  results_released INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  CHECK (ends_at > starts_at)
);

CREATE TABLE exam_classes (
  exam_id TEXT NOT NULL REFERENCES exams (id) ON DELETE CASCADE,
  class_id TEXT NOT NULL REFERENCES classes (id) ON DELETE CASCADE,
  PRIMARY KEY (exam_id, class_id)
);

CREATE TABLE exam_questions (
  exam_id TEXT NOT NULL REFERENCES exams (id) ON DELETE CASCADE,
  question_id TEXT NOT NULL REFERENCES questions (id) ON DELETE RESTRICT,
  position INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (exam_id, question_id)
);

CREATE TABLE attempts (
  id TEXT PRIMARY KEY,
  exam_id TEXT NOT NULL REFERENCES exams (id) ON DELETE CASCADE,
  student_id TEXT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  started_at INTEGER NOT NULL,
  deadline INTEGER NOT NULL,
  submitted_at INTEGER,
  score REAL,
  max_score REAL,
  question_order TEXT NOT NULL,       -- JSON list of question ids, as this student sees them
  option_orders TEXT NOT NULL DEFAULT '{}', -- JSON {question id: [2,0,1,3]}
  UNIQUE (exam_id, student_id)
);

CREATE TABLE answers (
  attempt_id TEXT NOT NULL REFERENCES attempts (id) ON DELETE CASCADE,
  question_id TEXT NOT NULL REFERENCES questions (id) ON DELETE CASCADE,
  answer TEXT,
  is_correct INTEGER,
  points_awarded REAL,
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (attempt_id, question_id)
);
''';
