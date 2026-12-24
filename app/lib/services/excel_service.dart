import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import 'class_table.dart';
import 'mark_sheet_xlsx.dart';
import 'save_file.dart';

class ExcelService {
  /// Builds the results workbook (students, then classes) and saves it.
  static Future<String?> exportResults({
    required String examTitle,
    required ExamResults results,
    required String Function(String key) t,
  }) async {
    final bytes = buildResults(examTitle: examTitle, results: results, t: t);
    return saveBytes(examTitle, bytes, 'xlsx', MimeType.microsoftExcel);
  }

  static Uint8List buildResults({
    required String examTitle,
    required ExamResults results,
    required String Function(String key) t,
  }) {
    final excel = Excel.createExcel();
    final studentsName = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[studentsName];
    final fmt = DateFormat('dd.MM.yyyy HH:mm');
    String nameOf(Subject s) => s.code == null ? s.name : t('subj.${s.code}');
    final several = results.subjects.length > 1;
    TextCellValue text(String v) => TextCellValue(v);

    sheet.appendRow([text(examTitle)]);
    sheet.appendRow([
      for (final h in [
        t('fullName'),
        t('username'),
        t('class'),
        if (several)
          for (final s in results.subjects) nameOf(s),
        t('score'),
        t('points'),
        t('percent'),
        t('mark'),
        t('submittedAt'),
        '',
      ])
        text(h)
    ]);
    for (final r in results.rows) {
      sheet.appendRow([
        text(r.fullName),
        text(r.username),
        text(r.className),
        if (several)
          for (final s in results.subjects)
            r.subjectScores[s.id] == null ? null : DoubleCellValue(r.subjectScores[s.id]!.score.toDouble()),
        r.score == null ? null : DoubleCellValue(r.score!.toDouble()),
        r.maxScore == null ? null : DoubleCellValue(r.maxScore!.toDouble()),
        r.percent == null ? null : DoubleCellValue(double.parse(r.percent!.toStringAsFixed(1))),
        r.mark == null ? null : IntCellValue(r.mark!),
        r.submittedAt == null ? null : text(fmt.format(r.submittedAt!)),
        text(t('status.${r.status}')),
      ]);
    }

    final classes = excel[t('classes')];
    classes.appendRow([for (final h in classTableHeader(t)) text(h)]);
    for (final row in classTableRows(results, t, nameOf)) {
      classes.appendRow([
        for (var i = 0; i < row.length; i++)
          i < 2 || int.tryParse(row[i]) == null ? text(row[i]) : IntCellValue(int.parse(row[i]))
      ]);
    }
    return Uint8List.fromList(excel.encode()!);
  }

  /// The mark sheets, one worksheet per class, and saves them.
  static Future<String?> exportMarkSheets({
    required String title,
    required ExamResults results,
    required String Function(String key) t,
  }) =>
      saveBytes('$title ${t('allResults')}', buildMarkSheets(results: results, t: t), 'xlsx', MimeType.microsoftExcel);

  static Uint8List buildMarkSheets({required ExamResults results, required String Function(String key) t}) =>
      buildMarkSheetXlsx(results: results, t: t);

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
