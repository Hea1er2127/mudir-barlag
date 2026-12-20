import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';

import '../models.dart';

class ExcelService {
  /// Builds the results workbook and saves it. Returns the saved path or name.
  static Future<String> exportResults({
    required String examTitle,
    required List<ResultRow> rows,
    required String Function(String key) t,
  }) async {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[sheetName];
    final fmt = DateFormat('dd.MM.yyyy HH:mm');

    sheet.appendRow([TextCellValue(examTitle)]);
    sheet.appendRow([
      TextCellValue(t('fullName')),
      TextCellValue(t('username')),
      TextCellValue(t('class')),
      TextCellValue(t('score')),
      TextCellValue(t('points')),
      TextCellValue(t('percent')),
      TextCellValue(t('submittedAt')),
      TextCellValue(''),
    ]);
    for (final r in rows) {
      sheet.appendRow([
        TextCellValue(r.fullName),
        TextCellValue(r.username),
        TextCellValue(r.className),
        r.score == null ? null : DoubleCellValue(r.score!.toDouble()),
        r.maxScore == null ? null : DoubleCellValue(r.maxScore!.toDouble()),
        r.percent == null ? null : DoubleCellValue(double.parse(r.percent!.toStringAsFixed(1))),
        r.submittedAt == null ? null : TextCellValue(fmt.format(r.submittedAt!)),
        TextCellValue(t('status.${r.status}')),
      ]);
    }

    final bytes = excel.encode()!;
    final safeName = examTitle.replaceAll(RegExp(r'[^\w\-а-яА-ЯёЁäçňöşüýžÄÇŇÖŞÜÝŽ ]'), '_');
    return FileSaver.instance.saveFile(
      name: safeName.isEmpty ? 'results' : safeName,
      bytes: Uint8List.fromList(bytes),
      fileExtension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  /// Reads a student list: full name, username, password per row; the first
  /// row is a header.
  static List<({String fullName, String username, String password})> readStudents(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    final table = excel.tables.values.first;
    final out = <({String fullName, String username, String password})>[];
    for (final row in table.rows.skip(1)) {
      String cell(int i) => i < row.length ? (row[i]?.value?.toString() ?? '').trim() : '';
      final name = cell(0), user = cell(1), pass = cell(2);
      if (name.isEmpty && user.isEmpty) continue;
      out.add((fullName: name, username: user.toLowerCase(), password: pass));
    }
    return out;
  }
}
