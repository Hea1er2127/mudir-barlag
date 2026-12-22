import 'dart:convert';
import 'dart:math';

/// A question parsed from the compact seed text.
///
/// Format: a line `#5` starts grade 5, then one question per line:
///   `s|question|right|wrong|wrong|wrong`   multiple choice, first option is right
///   `t|statement|+`  or `-`                true / false
///   `w|question|answer|other accepted`     short answer
class SeedQuestion {
  SeedQuestion(this.grade, this.type, this.body, this.options, this.correct);
  final int grade;
  final String type;
  final String body;
  final List<String> options;
  final Object correct;
}

List<SeedQuestion> parseSeed(String text) {
  final out = <SeedQuestion>[];
  var grade = 0;
  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#')) {
      grade = int.parse(line.substring(1));
      continue;
    }
    final p = line.split('|');
    if (grade == 0 || p.length < 3) throw FormatException('Bad seed line: $line');
    switch (p[0]) {
      case 's':
        // Mix the options once, so the right one is not always first.
        final options = p.sublist(2);
        final right = options.first;
        options.shuffle(Random(p[1].codeUnits.fold<int>(grade, (a, b) => (a * 31 + b) & 0x3fffffff)));
        out.add(SeedQuestion(grade, 'single', p[1], options, options.indexOf(right)));
      case 't':
        if (p[2] != '+' && p[2] != '-') throw FormatException('Bad seed line: $line');
        out.add(SeedQuestion(grade, 'true_false', p[1], const [], p[2] == '+'));
      case 'w':
        out.add(SeedQuestion(grade, 'short', p[1], const [], p.sublist(2)));
      default:
        throw FormatException('Bad seed line: $line');
    }
  }
  return out;
}
