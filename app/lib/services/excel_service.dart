import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import 'class_table.dart';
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

  static Uint8List buildMarkSheets({required ExamResults results, required String Function(String key) t}) {
    final excel = Excel.createExcel();
    final first = excel.getDefaultSheet() ?? 'Sheet1';
    TextCellValue text(String v) => TextCellValue(v);
    IntCellValue? number(int? v) => v == null ? null : IntCellValue(v);
    final sheets = markSheets(results);
    if (sheets.isNotEmpty) excel.rename(first, sheets.first.className);
    for (final m in sheets) {
      final sheet = excel[m.className];
      sheet.appendRow([text(m.className)]);
      sheet.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
          CellIndex.indexByColumnRow(columnIndex: results.subjects.length + 1, rowIndex: 0));
      sheet.appendRow([
        text('№'),
        text(t('fullName')),
        for (final s in results.subjects) text(s.code == null ? s.name : t('subj.${s.code}')),
        null,
        for (final mark in [2, 3, 4, 5]) IntCellValue(mark),
      ]);
      for (final (i, s) in m.students.indexed) {
        sheet.appendRow([
          IntCellValue(i + 1),
          text(s.row.fullName),
          for (final mark in s.marks) number(mark),
          null,
          for (final n in s.counts) IntCellValue(n),
        ]);
      }
      sheet.appendRow([]);
      for (final (mark, counts) in m.totals) {
        sheet.appendRow([null, IntCellValue(mark), for (final n in counts) IntCellValue(n)]);
      }
      sheet.setColumnWidth(0, 5);
      sheet.setColumnWidth(1, 28);
      for (var i = 0; i < results.subjects.length; i++) {
        sheet.setColumnWidth(i + 2, 18);
      }
    }
    return Uint8List.fromList(excel.encode()!);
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
