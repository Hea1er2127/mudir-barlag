import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/excel_service.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, required this.exam});
  final Exam exam;

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<ResultRow>>(
      load: () => backend.results(exam.id!),
      builder: (context, rows, reload) {
        final finished = rows.where((r) => r.percent != null).toList();
        final avg = finished.isEmpty
            ? null
            : finished.map((r) => r.percent!).reduce((a, b) => a + b) / finished.length;

        Future<void> export() async {
          try {
            final path = await ExcelService.exportResults(
              examTitle: exam.title,
              rows: rows,
              t: (k) => context.t(k),
            );
            if (context.mounted) showInfo(context, context.t('exported', {'file': path}));
          } catch (e) {
            if (context.mounted) showError(context, e);
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text('${exam.title} · ${context.t('results')}'),
            actions: [
              IconButton(icon: const Icon(Icons.refresh), onPressed: reload),
              IconButton(tooltip: context.t('exportExcel'), icon: const Icon(Icons.download), onPressed: export),
            ],
          ),
          body: ListView(padding: const EdgeInsets.all(12), children: [
            if (avg != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(context.t('average', {'value': '${avg.toStringAsFixed(1)}%'}),
                    style: Theme.of(context).textTheme.titleMedium),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(columns: [
                DataColumn(label: Text(context.t('fullName'))),
                DataColumn(label: Text(context.t('class'))),
                DataColumn(label: Text(context.t('score')), numeric: true),
                DataColumn(label: Text(context.t('percent')), numeric: true),
                DataColumn(label: Text(context.t('submittedAt'))),
              ], rows: [
                for (final r in rows)
                  DataRow(cells: [
                    DataCell(Text(r.fullName)),
                    DataCell(Text(r.className)),
                    DataCell(Text(r.score == null
                        ? context.t('status.${r.status}')
                        : '${fmtNum(r.score!)} / ${fmtNum(r.maxScore ?? 0)}')),
                    DataCell(Text(r.percent == null ? '' : r.percent!.toStringAsFixed(0))),
                    DataCell(Text(r.submittedAt == null ? '' : dateTimeFormat.format(r.submittedAt!))),
                  ]),
              ]),
            ),
          ]),
        );
      },
    );
  }
}
