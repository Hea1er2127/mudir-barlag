import 'package:sqlite3/sqlite3.dart';

/// Opens (and creates on first run) the exam database.
Database openExamDatabase(String path) {
  final db = path == ':memory:' ? sqlite3.openInMemory() : sqlite3.open(path);
  db.execute('PRAGMA foreign_keys = ON;');
  db.execute('PRAGMA journal_mode = WAL;');
  db.execute('PRAGMA busy_timeout = 5000;');
  _migrate(db);
  return db;
}

void _migrate(Database db) {
  final version = db.select('PRAGMA user_version').first.columnAt(0) as int;
  if (version < 1) {
    db.execute(_schemaV1);
    db.execute('PRAGMA user_version = 1;');
  }
}

// Times are milliseconds since 1970 (UTC). JSON columns hold JSON text.
const _schemaV1 = '''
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
