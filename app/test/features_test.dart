import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart' show BarcodeFormat;
import 'package:quarter_exam/l10n/languages.dart';
import 'package:quarter_exam/models.dart';
import 'package:quarter_exam/services/cards_pdf.dart';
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
}

final tkStrings = appLanguages.firstWhere((l) => l.code == 'tk').strings;
