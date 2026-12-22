import 'package:mudir_barlag_server/curriculum.dart';
import 'package:mudir_barlag_server/seed/all.dart';
import 'package:mudir_barlag_server/seed/seed.dart';
import 'package:test/test.dart';

void main() {
  test('every subject has exactly 10 questions for each grade it is taught in', () {
    expect(seedTexts.keys.toSet(), builtInSubjects.map((s) => s.code).toSet());
    final problems = <String>[];
    for (final s in builtInSubjects) {
      final questions = parseSeed(seedTexts[s.code]!);
      for (var g = minGrade; g <= maxGrade; g++) {
        final n = questions.where((q) => q.grade == g).length;
        final expected = s.taughtIn(g) ? 10 : 0;
        if (n != expected) problems.add('${s.code} grade $g: $n instead of $expected');
      }
    }
    expect(problems, isEmpty);
  });

  test('every question is well formed', () {
    final problems = <String>[];
    seedTexts.forEach((code, text) {
      final seen = <String>{};
      for (final q in parseSeed(text)) {
        final where = '$code ${q.grade}: ${q.body}';
        if (!seen.add('${q.grade} ${q.body} ${q.options.join()}')) problems.add('repeated: $where');
        if (q.type == 'single') {
          if (q.options.length != 4) problems.add('not 4 options: $where');
          if (q.options.toSet().length != q.options.length) problems.add('same option twice: $where');
        }
        if (q.body.trim().isEmpty || q.options.any((o) => o.trim().isEmpty)) problems.add('empty: $where');
      }
    });
    expect(problems, isEmpty);
  });
}
