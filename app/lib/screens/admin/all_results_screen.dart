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

class _ClassTable extends StatelessWidget {
  const _ClassTable({required this.results, required this.sheet});
  final ExamResults results;
  final MarkSheet sheet;

  @override
  Widget build(BuildContext context) {
    final bold = Theme.of(context).textTheme.titleSmall;
    DataColumn column(String label) => DataColumn(label: Text(label, style: bold));
    DataCell cell(Object? v) => DataCell(Text('${v ?? ''}'));
    final subjects = results.subjects;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(children: [
          Text(sheet.className, style: Theme.of(context).textTheme.headlineSmall),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 20,
              columns: [
                column('№'),
                column(context.t('fullName')),
                for (final s in subjects) column(subjectName(context, s.code, s.name)),
                for (final m in [2, 3, 4, 5]) column('«$m»'),
              ],
              rows: [
                for (final (i, s) in sheet.students.indexed)
                  DataRow(cells: [
                    cell(i + 1),
                    DataCell(
                      Text(s.row.fullName,
                          style: s.row.attemptId == null
                              ? null
                              : TextStyle(color: Theme.of(context).colorScheme.primary)),
                      onTap: s.row.attemptId == null
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ReviewScreen(attemptId: s.row.attemptId!, studentName: s.row.fullName))),
                    ),
                    for (final mark in s.marks) cell(mark),
                    for (final n in s.counts) cell(n),
                  ]),
                for (final (mark, counts) in sheet.totals)
                  DataRow(cells: [
                    cell(''),
                    DataCell(Text('«$mark»', style: bold)),
                    for (final n in counts) DataCell(Text('$n', style: bold)),
                    for (var i = 0; i < 4; i++) cell(''),
                  ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
