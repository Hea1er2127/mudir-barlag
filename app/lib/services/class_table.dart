import '../models.dart';

List<String> classTableHeader(String Function(String) t) => [
      t('class'),
      t('subject'),
      t('totalStudents'),
      t('took'),
      '5',
      '4',
      '3',
      '2',
      t('averagePercent'),
      t('hil'),
      t('yetishik'),
    ];

/// One line per class (and for all classes together when there are several),
/// for each subject and, with several subjects, for the whole exam.
List<List<String>> classTableRows(
    ExamResults results, String Function(String) t, String Function(Subject) nameOf) {
  final classNames = {for (final r in results.rows) r.className}.toList();
  final groups = <(String, List<ResultRow>)>[
    for (final c in classNames) (c, results.rows.where((r) => r.className == c).toList()),
    if (classNames.length > 1) (t('allClasses'), results.rows),
  ];
  final parts = <(String, String?)>[
    for (final s in results.subjects) (nameOf(s), s.id),
    if (results.subjects.length > 1) (t('overall'), null),
  ];
  String pct(double? v) => v == null ? '–' : v.toStringAsFixed(0);
  return [
    for (final (name, rows) in groups)
      for (final (part, id) in parts)
        () {
          // With one subject its figures are the whole exam's.
          final s = ClassStats.of(rows, subjectId: results.subjects.length > 1 ? id : null);
          return [
            name,
            part,
            '${s.total}',
            '${s.took}',
            for (final m in [5, 4, 3, 2]) '${s.marks[m]}',
            pct(s.averagePercent),
            pct(s.hil),
            pct(s.yetishik),
          ];
        }(),
  ];
}

/// One class's end-of-exam report, laid out like the school's own sheet: a line
/// per student with a mark per subject, then the class figures. Percentages are
/// out of every student of the class, whether or not they took the exam.
class MarkSheet {
  MarkSheet(this.className, this.students, this.subjectCount);
  final String className;
  final int subjectCount;

  /// [marks] per subject (null when not taken), [counts] of 2, 3, 4 and 5.
  final List<({ResultRow row, List<int?> marks, List<int> counts})> students;

  int get size => students.length;

  /// How many students got [mark] in subject number [subject].
  int bySubject(int mark, int subject) => students.where((s) => s.marks[subject] == mark).length;

  double _percent(int n) => size == 0 ? 0 : n * 100 / size;

  /// Ýetişik and hil of one subject.
  double subjectYetishik(int i) => _percent(bySubject(3, i) + bySubject(4, i) + bySubject(5, i));
  double subjectHil(int i) => _percent(bySubject(4, i) + bySubject(5, i));

  /// "5": only fives.
  int get allFives => students.where((s) => s.counts[3] == subjectCount).length;

  /// "5-4": fours and fives, at least one four.
  int get foursAndFives => students.where((s) => s.counts[0] == 0 && s.counts[1] == 0 && s.counts[2] > 0).length;

  /// "3": at least one three and no two.
  int get withThrees => students.where((s) => s.counts[0] == 0 && s.counts[1] > 0).length;

  double get classYetishik => _percent(allFives + foursAndFives + withThrees);
  double get classHil => _percent(allFives + foursAndFives);
}

List<MarkSheet> markSheets(ExamResults results) => [
      for (final name in {for (final r in results.rows) r.className})
        MarkSheet(name, [
          for (final r in results.rows.where((r) => r.className == name))
            () {
              final marks = [for (final s in results.subjects) r.subjectScores[s.id]?.mark];
              return (row: r, marks: marks, counts: [for (final m in [2, 3, 4, 5]) marks.where((x) => x == m).length]);
            }(),
        ], results.subjects.length),
    ];
