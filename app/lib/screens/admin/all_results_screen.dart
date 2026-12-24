import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../services/class_table.dart';
import '../../services/excel_service.dart';
import '../../widgets/common.dart';
import '../student/review_screen.dart';

/// Every student's marks after an exam has closed, one table per class:
/// students down the side, subjects across the top. Tapping a name shows that
/// student's answers.
class AllResultsScreen extends StatelessWidget {
  const AllResultsScreen({super.key, required this.exam});
  final Exam exam;

  Future<void> _export(BuildContext context) async {
    try {
      final results = await backend.results(exam.id!);
      if (!context.mounted) return;
      final path = await ExcelService.exportMarkSheets(title: exam.title, results: results, t: context.t);
      if (path != null && context.mounted) showInfo(context, context.t('exported', {'file': path}));
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${exam.title} · ${context.t('allResults')}', overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(tooltip: context.t('exportExcel'), icon: const Icon(Icons.download), onPressed: () => _export(context)),
        ],
      ),
      body: AsyncView<ExamResults>(
        load: () => backend.results(exam.id!),
        builder: (context, results, _) => results.rows.isEmpty
            ? const EmptyState()
            : ListView(padding: const EdgeInsets.all(12), children: [
                for (final sheet in markSheets(results)) _ClassTable(results: results, sheet: sheet),
              ]),
      ),
    );
  }
}

// Three shades of orange, with dark text, on every app background.
const _orange = Color(0xFFE8740C);
const _peach = Color(0xFFFFD9B0);
const _cream = Color(0xFFFFF4E8);
const _ink = Color(0xFF3A2410);

class _ClassTable extends StatelessWidget {
  const _ClassTable({required this.results, required this.sheet});
  final ExamResults results;
  final MarkSheet sheet;

  Widget _cell(Object? v, {bool bold = false, Color color = _ink, bool left = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Text('${v ?? ''}',
            textAlign: left ? TextAlign.left : TextAlign.center,
            style: TextStyle(color: color, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      );

  /// A mark in a round bubble; 2s stand out in the strong orange.
  Widget _bubble(int? mark) => mark == null
      ? const SizedBox.shrink()
      : Center(
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration:
                BoxDecoration(color: mark == 2 ? _orange : _peach, borderRadius: BorderRadius.circular(20)),
            child: Text('$mark',
                style: TextStyle(color: mark == 2 ? Colors.white : _ink, fontWeight: FontWeight.w700)),
          ),
        );

  Widget _name(BuildContext context, ResultRow row) {
    if (row.attemptId == null) return _cell(row.fullName, left: true);
    return InkWell(
      onTap: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => ReviewScreen(attemptId: row.attemptId!, studentName: row.fullName))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Text(row.fullName,
            style: const TextStyle(color: _ink, fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
      ),
    );
  }

  Widget _chip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: _peach, borderRadius: BorderRadius.circular(24)),
        child: Text(text, style: const TextStyle(color: _ink, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final subjects = results.subjects;
    final columns = [for (var i = 0; i < subjects.length; i++) i];
    Widget head(String label) => _cell(label, bold: true, color: Colors.white);
    TableRow summary(String label, List<String> values) => TableRow(
          decoration: const BoxDecoration(color: _peach),
          children: [
            _cell(null),
            _cell(label, bold: true, left: true),
            for (final v in values) _cell(v, bold: true),
            for (var i = 0; i < 4; i++) _cell(null),
          ],
        );
    const line = BorderSide(color: Color(0xFFF2AC6B));

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _peach, width: 2),
        ),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 6),
            decoration: BoxDecoration(color: _orange, borderRadius: BorderRadius.circular(24)),
            child: Text(sheet.className,
                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              // Drawn on top, so row colours do not cover the rounded edge.
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.fromBorderSide(line),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  border: const TableBorder(horizontalInside: line, verticalInside: line),
                  children: [
                    TableRow(decoration: const BoxDecoration(color: _orange), children: [
                      head(context.t('r.number')),
                      head(context.t('r.name')),
                      for (final s in subjects) head(subjectName(context, s.code, s.name)),
                      for (final m in [2, 3, 4, 5]) head('«$m»'),
                    ]),
                    for (final (i, s) in sheet.students.indexed)
                      TableRow(
                        decoration: BoxDecoration(color: i.isOdd ? _cream : Colors.white),
                        children: [
                          _cell(i + 1),
                          _name(context, s.row),
                          for (final mark in s.marks) _bubble(mark),
                          for (final n in s.counts) _cell(n),
                        ],
                      ),
                    for (final m in [2, 3, 4, 5])
                      summary(context.t('r.mark$m'), [for (final i in columns) '${sheet.bySubject(m, i)}']),
                    summary(context.t('yetishik'),
                        [for (final i in columns) sheet.subjectYetishik(i).toStringAsFixed(0)]),
                    summary(context.t('r.hil'), [for (final i in columns) sheet.subjectHil(i).toStringAsFixed(0)]),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(context.t('r.byClass'), style: const TextStyle(color: _ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            _chip('"5": ${sheet.allFives}'),
            _chip('"5-4": ${sheet.foursAndFives}'),
            _chip('"3": ${sheet.withThrees}'),
            _chip('${context.t('yetishik')}: ${sheet.classYetishik.toStringAsFixed(0)}'),
            _chip('${context.t('r.hil')}: ${sheet.classHil.toStringAsFixed(0)}'),
            _chip('${context.t('r.students')} ${sheet.size}'),
          ]),
          const SizedBox(height: 4),
        ]),
      ),
    );
  }
}
