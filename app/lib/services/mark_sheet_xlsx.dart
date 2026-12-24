import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';

import '../models.dart';
import 'class_table.dart';

// Cell looks; the order matches <cellXfs> in [_styles].
const _header = 1, _turned = 2, _name = 3, _mark = 4, _figure = 5, _label = 6;

/// The school's end-of-exam report as an .xlsx file, one worksheet per class,
/// formulas included so that a mark corrected by hand updates the figures.
///
/// Written directly because the `excel` package loses cell styles (turned
/// headings, borders) and cannot store a formula together with its result.
Uint8List buildMarkSheetXlsx({required ExamResults results, required String Function(String key) t}) {
  var sheets = [for (final m in markSheets(results)) (m.className, _sheetXml(m, results.subjects, t))];
  if (sheets.isEmpty) sheets = [('—', _wrap('', const [], const []))];

  final archive = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n$content');
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  const ns = 'http://schemas.openxmlformats.org';
  const sheetType = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final ids = [for (var i = 1; i <= sheets.length; i++) i];
  add('[Content_Types].xml', '<Types xmlns="$ns/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="$sheetType.sheet.main+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="$sheetType.styles+xml"/>'
      '${[for (final i in ids) '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$sheetType.worksheet+xml"/>'].join()}'
      '</Types>');
  add('_rels/.rels', '<Relationships xmlns="$ns/package/2006/relationships">'
      '<Relationship Id="rId1" Type="$ns/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>');
  add('xl/workbook.xml', '<workbook xmlns="$ns/spreadsheetml/2006/main" xmlns:r="$ns/officeDocument/2006/relationships">'
      '<sheets>${[for (final i in ids) '<sheet name="${_escape(sheets[i - 1].$1)}" sheetId="$i" r:id="rId$i"/>'].join()}</sheets>'
      '<calcPr fullCalcOnLoad="1"/></workbook>');
  add('xl/_rels/workbook.xml.rels', '<Relationships xmlns="$ns/package/2006/relationships">'
      '${[for (final i in ids) '<Relationship Id="rId$i" Type="$ns/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}'
      '<Relationship Id="rId${ids.length + 1}" Type="$ns/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>');
  add('xl/styles.xml', _styles);
  for (final i in ids) {
    add('xl/worksheets/sheet$i.xml', sheets[i - 1].$2);
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

String _xf(int font, {String align = 'center', int turn = 0}) =>
    '<xf numFmtId="1" fontId="$font" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" '
    'applyBorder="1" applyAlignment="1"><alignment horizontal="$align" vertical="center" wrapText="1" '
    'textRotation="$turn"/></xf>';

String _font(String name, {bool bold = false}) =>
    '<font>${bold ? '<b/>' : ''}<i/><sz val="10"/><name val="$name"/></font>';

final _styles = '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<fonts count="3"><font><sz val="11"/><name val="Calibri"/></font>'
    '${_font('Calibri', bold: true)}${_font('Times New Roman')}</fonts>'
    '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>'
    '<borders count="2"><border/><border><left style="thin"/><right style="thin"/><top style="thin"/>'
    '<bottom style="thin"/><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="7"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '${_xf(1)}${_xf(1, turn: 90)}${_xf(2, align: 'left')}${_xf(2)}${_xf(1)}${_xf(1, align: 'left')}'
    '</cellXfs></styleSheet>';

String _escape(String s) => s
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Column letters: 0 is A.
String _col(int c) => c < 26 ? String.fromCharCode(65 + c) : _col(c ~/ 26 - 1) + _col(c % 26);

String _wrap(String rows, List<String> merges, List<double> widths) =>
    '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>'
    '${widths.isEmpty ? '' : '<cols>${[for (final (i, w) in widths.indexed) '<col min="${i + 1}" max="${i + 1}" width="$w" customWidth="1"/>'].join()}</cols>'}'
    '<sheetData>$rows</sheetData>'
    '${merges.isEmpty ? '' : '<mergeCells count="${merges.length}">${[for (final m in merges) '<mergeCell ref="$m"/>'].join()}</mergeCells>'}'
    '<pageMargins left="0.3" right="0.3" top="0.4" bottom="0.4" header="0" footer="0"/>'
    // A4, landscape, the whole width on one page.
    '<pageSetup paperSize="9" orientation="landscape" fitToWidth="1" fitToHeight="0"/>'
    '</worksheet>';

String _sheetXml(MarkSheet m, List<Subject> subjects, String Function(String) t) {
  final n = subjects.length;
  // Columns: number, name, subjects, counts of 2 to 5, missed lessons.
  final counts = 2 + n, missed = counts + 4;

  final cells = <int, Map<int, String>>{};
  final merges = <String>[];

  /// Puts a bordered cell at [column], [row] (both from 0), merged up to
  /// [toColumn] and [toRow]. [value] is a String or num; with [formula] it is
  /// the formula's result.
  void put(int column, int row, Object? value, {int look = _figure, int? toColumn, int? toRow, String? formula}) {
    final right = toColumn ?? column, bottom = toRow ?? row;
    if (right != column || bottom != row) merges.add('${_col(column)}${row + 1}:${_col(right)}${bottom + 1}');
    for (var r = row; r <= bottom; r++) {
      for (var c = column; c <= right; c++) {
        final open = '<c r="${_col(c)}${r + 1}" s="$look"';
        final first = r == row && c == column;
        (cells[r] ??= {})[c] = !first || (value == null && formula == null)
            ? '$open/>'
            : formula != null
                ? '$open><f>${_escape(formula)}</f><v>$value</v></c>'
                : value is num
                    ? '$open><v>$value</v></c>'
                    : '$open t="inlineStr"><is><t xml:space="preserve">${_escape('$value')}</t></is></c>';
      }
    }
  }

  // Header, two rows high.
  put(0, 0, t('r.number'), look: _header, toRow: 1);
  put(1, 0, t('r.name'), look: _header, toRow: 1);
  for (final (i, s) in subjects.indexed) {
    put(2 + i, 0, s.code == null ? s.name : t('subj.${s.code}'), look: _turned, toRow: 1);
  }
  for (var k = 0; k < 4; k++) {
    put(counts + k, 0, t('r.mark${k + 2}'), look: _turned, toRow: 1);
  }
  put(missed, 0, t('r.missed'), look: _header, toColumn: missed + 2);
  put(missed, 1, t('r.excused'), look: _header);
  put(missed + 1, 1, t('r.unexcused'), look: _header);
  put(missed + 2, 1, t('r.total'), look: _header);

  // Students. Rows in formulas are numbered from 1.
  final lastRow = 2 + m.size;
  for (final (i, s) in m.students.indexed) {
    final r = 2 + i, row = r + 1;
    put(0, r, i + 1, look: _mark);
    put(1, r, s.row.fullName, look: _name);
    for (var j = 0; j < n; j++) {
      put(2 + j, r, s.marks[j], look: _mark);
    }
    for (var k = 0; k < 4; k++) {
      put(counts + k, r, s.counts[k], formula: 'COUNTIF(C$row:${_col(1 + n)}$row,${k + 2})');
    }
    // Missed lessons are written in by the teacher.
    for (var k = 0; k < 3; k++) {
      put(missed + k, r, null, look: _mark);
    }
  }

  String column(int c) => '${_col(c)}3:${_col(c)}$lastRow';
  final totals = 2 + m.size;
  put(2, totals, t('r.totalMarks'), toColumn: 1 + n);
  for (var k = 0; k < 7; k++) {
    final c = counts + k;
    final sum = k < 4 ? m.students.fold(0, (a, s) => a + s.counts[k]) : 0;
    put(c, totals, sum, formula: 'SUM(${column(c)})');
  }

  // How many of each mark in every subject.
  put(1, totals + 1, t('r.bySubject'), look: _label);
  for (var k = 0; k < 4; k++) {
    final r = totals + 2 + k;
    put(1, r, t('r.mark${k + 2}'), look: _label);
    for (var j = 0; j < n; j++) {
      put(2 + j, r, m.bySubject(k + 2, j), formula: 'COUNTIF(${column(2 + j)},${k + 2})');
    }
  }
  String cell(int c, int r) => '${_col(c)}${r + 1}';
  final yetishik = totals + 7, hil = totals + 8;
  put(1, yetishik, t('yetishik'), look: _label);
  put(1, hil, t('r.hil'), look: _label);
  for (var j = 0; j < n; j++) {
    final threes = cell(2 + j, totals + 3), fours = cell(2 + j, totals + 4), fives = cell(2 + j, totals + 5);
    put(2 + j, yetishik, m.subjectYetishik(j), formula: '($threes+$fours+$fives)*100/${m.size}');
    put(2 + j, hil, m.subjectHil(j), formula: '($fours+$fives)*100/${m.size}');
  }

  // The class as a whole, under the count columns.
  final label = counts + 1, from = counts + 2, to = counts + 3;
  final two = column(counts), three = column(counts + 1), four = column(counts + 2), five = column(counts + 3);
  final groups = [
    ('"5"-', m.allFives, 'COUNTIF($five,$n)'),
    ('"5-4"-', m.foursAndFives, 'COUNTIFS($two,0,$three,0,$four,">0")'),
    ('"3"-', m.withThrees, 'COUNTIFS($two,0,$three,">0")'),
  ];
  for (final (k, (title, value, formula)) in groups.indexed) {
    put(label, totals + 2 + k, title);
    put(from, totals + 2 + k, value, formula: formula, toColumn: to);
  }
  final a = cell(from, totals + 2), b = cell(from, totals + 3), c = cell(from, totals + 4);
  put(label, totals + 6, t('r.byClass'), toColumn: to);
  put(label, yetishik, m.classYetishik, formula: '($a+$b+$c)*100/${m.size}', toColumn: to);
  put(label, hil, m.classHil, formula: '($a+$b)*100/${m.size}', toColumn: to);

  // Students in the class. Boys and girls are written in by hand.
  put(missed + 1, totals + 4, t('r.students'), toColumn: missed + 2);
  for (final (k, key, value) in [(6, 'r.boys', null), (7, 'r.girls', null), (8, 'r.total2', m.size)]) {
    put(missed + 1, totals + k, t(key), look: _label);
    put(missed + 2, totals + k, value);
  }

  final rows = [
    for (final r in cells.keys.toList()..sort())
      '<row r="${r + 1}"${r == 0 ? ' ht="30" customHeight="1"' : r == 1 ? ' ht="80" customHeight="1"' : ''}>'
          '${[for (final c in cells[r]!.keys.toList()..sort()) cells[r]![c]].join()}</row>',
  ].join();
  return _wrap(rows, merges, [4.5, 30, for (var i = 0; i < n + 4; i++) 6, 10, 10, 10]);
}
