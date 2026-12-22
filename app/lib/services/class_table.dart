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

/// One class's marks: a line per student and, underneath, how many of each
/// mark every subject got.
class MarkSheet {
  MarkSheet(this.className, this.students, this.totals);
  final String className;

  /// [marks] per subject (null when not taken), [counts] of 2, 3, 4 and 5.
  final List<({ResultRow row, List<int?> marks, List<int> counts})> students;

  /// For 5, 4, 3 and 2: how many students got it in each subject.
  final List<(int, List<int>)> totals;
}

List<MarkSheet> markSheets(ExamResults results) => [
      for (final name in {for (final r in results.rows) r.className})
        () {
          final students = [
            for (final r in results.rows.where((r) => r.className == name))
              () {
                final marks = [for (final s in results.subjects) r.subjectScores[s.id]?.mark];
                return (row: r, marks: marks, counts: [for (final m in [2, 3, 4, 5]) marks.where((x) => x == m).length]);
              }(),
          ];
          return MarkSheet(name, students, [
            for (final m in [5, 4, 3, 2])
              (m, [for (var i = 0; i < results.subjects.length; i++) students.where((s) => s.marks[i] == m).length]),
          ]);
        }(),
    ];
