import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart' show BarcodeFormat;
import 'package:quarter_exam/l10n/languages.dart';
import 'package:quarter_exam/models.dart';
import 'package:quarter_exam/services/cards_pdf.dart';
import 'package:quarter_exam/services/class_table.dart';
import 'package:quarter_exam/services/excel_service.dart';
import 'package:quarter_exam/services/qr_card.dart';

ResultRow row(String cls, int? mark, num score) => ResultRow(
    fullName: 'Aman', username: 'aman', className: cls, status: mark == null ? 'not_started' : 'finished',
    score: mark == null ? null : score, maxScore: mark == null ? null : 10, mark: mark);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('hil is 4 and 5, ýetişik is 3 to 5, both out of those who took it', () {
    final s = ClassStats.of([row('9A', 5, 9), row('9A', 4, 8), row('9A', 3, 5), row('9A', 2, 2), row('9A', null, 0)]);
    expect([s.total, s.took], [5, 4]);
    expect([s.hil, s.yetishik, s.averagePercent], [50, 75, 60]);
    final none = ClassStats.of([row('9A', null, 0)]);
    expect([none.hil, none.yetishik], [null, null]);
  });

  test('QR card text round trip, other codes refused', () {
    expect(decodeCard(encodeCard('http://192.168.1.10:8080', 'abc')), (url: 'http://192.168.1.10:8080', token: 'abc'));
    for (final bad in [null, '', 'https://example.com', 'mudir1|ftp://x|abc', 'mudir1|http://x|']) {
      expect(decodeCard(bad), isNull, reason: '$bad');
    }
  });

  test('cards PDF builds with Turkmen and Russian names', () async {
    final bytes = await buildCardsPdf(
      cards: [
        for (var i = 0; i < 20; i++)
          QrCard(fullName: 'Çaryýew Döwlet Иванов $i', username: 'u$i', token: 'token$i')
      ],
      className: '9Ç',
      serverUrl: 'http://192.168.1.10:8080',
      hint: 'Girmek',
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(BarcodeFormat.qrCode, isNotNull);
  });

  test('Excel has a students sheet and a class sheet', () {
    final results = ExamResults(
      subjects: [Subject(id: 'm', name: 'Matematika', code: 'math')],
      rows: [row('9A', 5, 9), row('9B', 3, 5)],
    );
    final excel = Excel.decodeBytes(
        ExcelService.buildResults(examTitle: 'Q2', results: results, t: (k) => tkStrings[k] ?? k));
    final classes = excel.tables[tkStrings['classes']]!;
    expect(classes.rows, hasLength(4)); // header, 9A, 9B, all classes
  });

  test('mark sheet: marks per subject, counts per student and per subject, Excel per class', () {
    ResultRow student(String cls, String name, List<int?> marks) => ResultRow(
          fullName: name, username: name, className: cls, status: 'finished',
          subjectScores: {
            for (final (i, m) in marks.indexed)
              if (m != null) 's$i': (score: 1, max: 1, mark: m)
          },
        );
    final results = ExamResults(subjects: [
      Subject(id: 's0', name: 'Matematika', code: 'math'),
      Subject(id: 's1', name: 'Fizika', code: 'physics'),
    ], rows: [
      student('9A', 'Aman', [5, 5]),
      student('9A', 'Maya', [4, null]),
      student('9B', 'Jeren', [2, 3]),
    ]);
    final sheets = markSheets(results);
    expect(sheets.map((s) => s.className), ['9A', '9B']);
    final a = sheets.first;
    expect(a.students.first.counts, [0, 0, 0, 2]); // 2, 3, 4, 5
    expect([a.bySubject(5, 0), a.bySubject(4, 0), a.bySubject(5, 1)], [1, 1, 1]);
    // Out of both students, though Maya has no physics mark.
    expect([a.subjectYetishik(1), a.subjectHil(1)], [50, 50]);
    expect([a.allFives, a.foursAndFives, a.withThrees, a.classYetishik], [1, 1, 0, 100]);

    final excel = Excel.decodeBytes(ExcelService.buildMarkSheets(results: results, t: (k) => tkStrings[k] ?? k));
    expect(excel.tables.keys, ['9A', '9B']);
    String? value(String cell) => excel.tables['9A']!.cell(CellIndex.indexByString(cell)).value?.toString();
    expect([value('A1'), value('C1'), value('B3'), value('C3')], ['t/b', 'Matematika', 'Aman', '5']);
    expect(value('E3'), contains('COUNTIF(C3:D3,2)'));
    expect(value('B5'), isNull);
    expect(value('C5'), 'Jemi: 2,3,4,5-lik bahalar');
  });
}

final tkStrings = appLanguages.firstWhere((l) => l.code == 'tk').strings;
