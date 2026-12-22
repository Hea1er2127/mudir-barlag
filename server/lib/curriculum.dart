/// Built-in school data: class letters, subjects and the marks scale.
library;

/// Grades that have classes.
const minGrade = 3;
const maxGrade = 12;

/// Class letters from A to L in the order of the Turkmen alphabet.
const classLetters = ['A', 'B', 'Ç', 'D', 'E', 'Ä', 'F', 'G', 'H', 'I', 'J', 'Ž', 'K', 'L'];

class BuiltInSubject {
  const BuiltInSubject(this.code, this.name, this.fromGrade, this.toGrade);

  /// Stable key; the app translates it.
  final String code;

  /// Turkmen name, stored in the database.
  final String name;
  final int fromGrade;
  final int toGrade;

  bool taughtIn(int grade) => grade >= fromGrade && grade <= toGrade;
}

const builtInSubjects = [
  BuiltInSubject('turkmen', 'Türkmen dili', 3, 12),
  BuiltInSubject('literature', 'Edebiýat', 3, 12),
  BuiltInSubject('russian', 'Rus dili', 3, 12),
  BuiltInSubject('english', 'Iňlis dili', 3, 12),
  BuiltInSubject('math', 'Matematika', 3, 12),
  BuiltInSubject('physics', 'Fizika', 7, 12),
  BuiltInSubject('chemistry', 'Himiýa', 8, 12),
  BuiltInSubject('biology', 'Biologiýa', 6, 12),
  BuiltInSubject('geography', 'Geografiýa', 6, 11),
  BuiltInSubject('history', 'Taryh', 5, 12),
  BuiltInSubject('informatics', 'Informatika', 5, 12),
  BuiltInSubject('nature', 'Tebigaty öwreniş', 3, 5),
  BuiltInSubject('society', 'Jemgyýeti öwreniş', 8, 12),
  BuiltInSubject('economics', 'Ykdysadyýetiň esaslary', 10, 12),
  BuiltInSubject('drawing', 'Çyzuw', 8, 9),
];

/// School mark from 2 to 5 for [score] out of [max].
/// The lowest percentage that earns each mark; below [three] is a 2.
typedef MarkLimits = ({int five, int four, int three});

const MarkLimits defaultMarkLimits = (five: 85, four: 70, three: 50);

int markFor(num score, num max, [MarkLimits limits = defaultMarkLimits]) {
  final percent = max > 0 ? score * 100 / max : 0;
  if (percent >= limits.five) return 5;
  if (percent >= limits.four) return 4;
  if (percent >= limits.three) return 3;
  return 2;
}
