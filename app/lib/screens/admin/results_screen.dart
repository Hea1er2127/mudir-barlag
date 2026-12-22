import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../services/class_table.dart';
import '../../services/excel_service.dart';
import '../../widgets/common.dart';

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, required this.exam});
  final Exam exam;

  @override
  Widget build(BuildContext context) {
    return AsyncView<ExamResults>(
      load: () => backend.results(exam.id!),
      builder: (context, results, reload) {
        final rows = results.rows;
        final several = results.subjects.length > 1;
        String tr(String k) => context.t(k);

        Future<void> export() async {
          try {
            final path = await ExcelService.exportResults(
              examTitle: exam.title,
              results: results,
              t: (k) => context.t(k),
            );
            if (path != null && context.mounted) showInfo(context, context.t('exported', {'file': path}));
          } catch (e) {
            if (context.mounted) showError(context, e);
          }
        }

        final heading = Theme.of(context).textTheme.titleMedium;
        Widget table(List<String> header, List<List<String>> data) => Card(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 24,
                  columns: [for (final h in header) DataColumn(label: Text(h))],
                  rows: [
                    for (final r in data) DataRow(cells: [for (final c in r) DataCell(Text(c))])
                  ],
                ),
              ),
            );

        return Scaffold(
          appBar: AppBar(
            title: Text('${exam.title} · ${context.t('results')}'),
            actions: [
              IconButton(icon: const Icon(Icons.refresh), onPressed: reload),
              IconButton(tooltip: context.t('exportExcel'), icon: const Icon(Icons.download), onPressed: export),
            ],
          ),
          body: ListView(padding: const EdgeInsets.all(12), children: [
            Padding(padding: const EdgeInsets.all(8), child: Text(tr('classResults'), style: heading)),
            table(
              classTableHeader(tr),
              classTableRows(results, tr, (s) => subjectName(context, s.code, s.name)),
            ),
            const SizedBox(height: 16),
            Padding(padding: const EdgeInsets.all(8), child: Text(tr('studentResults'), style: heading)),
            table(
              [
                tr('fullName'),
                tr('class'),
                if (several)
                  for (final s in results.subjects) subjectName(context, s.code, s.name),
                tr('score'),
                tr('percent'),
                tr('mark'),
                tr('submittedAt'),
              ],
              [
                for (final r in rows)
                  [
                    r.fullName,
                    r.className,
                    if (several)
                      for (final s in results.subjects) _subjectCell(r.subjectScores[s.id]),
                    r.score == null ? tr('status.${r.status}') : '${fmtNum(r.score!)} / ${fmtNum(r.maxScore ?? 0)}',
                    r.percent == null ? '' : r.percent!.toStringAsFixed(0),
                    r.mark == null ? '' : '${r.mark}',
                    r.submittedAt == null ? '' : dateTimeFormat.format(r.submittedAt!),
                  ],
              ],
            ),
          ]),
        );
      },
    );
  }

  static String _subjectCell(SubjectScore? s) => s == null ? '' : '${fmtNum(s.score)} / ${fmtNum(s.max)} (${s.mark})';
}
