import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';
import 'question_editor.dart';

/// Question bank, filtered by subject and searchable.
class QuestionsScreen extends StatefulWidget {
  const QuestionsScreen({super.key});

  @override
  State<QuestionsScreen> createState() => _QuestionsScreenState();
}

class _QuestionsScreenState extends State<QuestionsScreen> {
  String? _subjectId;
  String _search = '';
  int _version = 0;

  void _reload() => setState(() => _version++);

  Future<void> _edit(List<Subject> subjects, [Question? q]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => QuestionEditor(subjects: subjects, question: q, subjectId: _subjectId)),
    );
    if (saved == true) _reload();
  }

  Future<void> _delete(Question q) async {
    if (!await confirmDialog(context, context.t('confirmDelete', {'name': q.body}))) return;
    try {
      await backend.deleteQuestion(q.id!);
      _reload();
    } catch (e) {
      if (!mounted) return;
      isInUse(e) ? showInfo(context, context.t('questionInUse')) : showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<(List<Subject>, List<Question>)>(
      key: ValueKey((_subjectId, _version)),
      load: () async => (await backend.subjects(), await backend.questions(subjectId: _subjectId)),
      builder: (context, data, _) {
        final (subjects, all) = data;
        final subjectName = {for (final s in subjects) s.id: s.name};
        final s = _search.toLowerCase();
        final questions = s.isEmpty
            ? all
            : all.where((q) => q.body.toLowerCase().contains(s) || q.topic.toLowerCase().contains(s)).toList();

        return Scaffold(
          floatingActionButton: subjects.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _edit(subjects), icon: const Icon(Icons.add), label: Text(context.t('newQuestion'))),
          body: ListView(padding: const EdgeInsets.only(bottom: 88), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Wrap(spacing: 12, runSpacing: 12, children: [
                SizedBox(
                  width: 260,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _subjectId,
                    decoration: InputDecoration(labelText: context.t('subject')),
                    items: [
                      DropdownMenuItem(value: null, child: Text(context.t('allSubjects'))),
                      for (final s in subjects) DropdownMenuItem(value: s.id, child: Text(s.name)),
                    ],
                    onChanged: (v) => setState(() => _subjectId = v),
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: TextFormField(
                    initialValue: _search,
                    decoration: InputDecoration(labelText: context.t('search'), prefixIcon: const Icon(Icons.search)),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
              ]),
            ),
            if (subjects.isEmpty)
              Padding(padding: const EdgeInsets.all(24), child: Text(context.t('newSubject'))),
            if (questions.isEmpty && subjects.isNotEmpty) const SizedBox(height: 200, child: EmptyState()),
            for (final q in questions)
              ListTile(
                leading: Icon(switch (q.type) {
                  QuestionType.single => Icons.radio_button_checked,
                  QuestionType.trueFalse => Icons.rule,
                  QuestionType.short => Icons.short_text,
                }),
                title: Text(q.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text([
                  subjectName[q.subjectId] ?? '',
                  if (q.topic.isNotEmpty) q.topic,
                  context.t('type.${q.type.value}'),
                  '${fmtNum(q.points)} ${context.t('points')}',
                ].join(' · ')),
                onTap: () => _edit(subjects, q),
                trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(q)),
              ),
          ]),
        );
      },
    );
  }
}
