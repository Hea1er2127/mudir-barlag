import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';
import 'exam_editor.dart';
import 'all_results_screen.dart';
import 'results_screen.dart';

class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  int _version = 0;

  void _reload() => setState(() => _version++);

  Future<void> _edit([Exam? e]) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ExamEditor(exam: e)));
    if (saved == true) _reload();
  }

  Future<void> _flag(Exam e, String column, bool value) async {
    try {
      await backend.setExamFlag(e.id!, column, value);
      _reload();
    } catch (err) {
      if (mounted) showError(context, err);
    }
  }

  Future<void> _delete(Exam e) async {
    if (!await confirmDialog(context, context.t('confirmDelete', {'name': e.title}))) return;
    try {
      await backend.deleteExam(e.id!);
      _reload();
    } catch (err) {
      if (mounted) showError(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Exam>>(
      key: ValueKey(_version),
      load: backend.exams,
      builder: (context, exams, _) {
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
              onPressed: _edit, icon: const Icon(Icons.add), label: Text(context.t('newExam'))),
          body: exams.isEmpty
              ? const EmptyState()
              : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 88), children: [
                  for (final e in exams)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(
                              child: Text(e.title, style: Theme.of(context).textTheme.titleMedium),
                            ),
                            IconButton(tooltip: context.t('edit'), icon: const Icon(Icons.edit), onPressed: () => _edit(e)),
                            IconButton(
                                tooltip: context.t('delete'),
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(e)),
                          ]),
                          Text([
                            subjectNames(context, e.subjects),
                            '${dateTimeFormat.format(e.startsAt)} – ${dateTimeFormat.format(e.endsAt)}',
                            context.t('minutes', {'n': e.durationMinutes}),
                            context.t('questionCount', {'n': e.questionIds.length}),
                          ].join(' · ')),
                          const SizedBox(height: 4),
                          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            FilterChip(
                              label: Text(context.t('published')),
                              selected: e.published,
                              onSelected: (v) => _flag(e, 'published', v),
                            ),
                            FilterChip(
                              label: Text(context.t('resultsReleased')),
                              selected: e.resultsReleased,
                              onSelected: (v) => _flag(e, 'results_released', v),
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.bar_chart),
                              label: Text(context.t('results')),
                              onPressed: () => Navigator.push(
                                  context, MaterialPageRoute(builder: (_) => ResultsScreen(exam: e))),
                            ),
                            // Once the exam has closed for everyone.
                            if (DateTime.now().isAfter(e.endsAt))
                              TextButton.icon(
                                icon: const Icon(Icons.table_chart),
                                label: Text(context.t('allResults')),
                                onPressed: () => Navigator.push(
                                    context, MaterialPageRoute(builder: (_) => AllResultsScreen(exam: e))),
                              ),
                          ]),
                        ]),
                      ),
                    ),
                ]),
        );
      },
    );
  }
}
