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
  int? _grade;
  String _search = '';
  int _version = 0;

  void _reload() => setState(() => _version++);

  Future<void> _edit(List<Subject> subjects, [Question? q]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => QuestionEditor(subjects: subjects, question: q, subjectId: _subjectId, grade: _grade)),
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

  Widget _tile(Question q, List<Subject> subjects, Map<String, String> names) => ListTile(
        leading: Icon(switch (q.type) {
          QuestionType.single => Icons.radio_button_checked,
          QuestionType.trueFalse => Icons.rule,
          QuestionType.short => Icons.short_text,
        }),
        title: Text(q.body, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text([
          names[q.subjectId] ?? '',
          q.grade == null ? context.t('anyGrade') : context.t('gradeN', {'n': q.grade}),
          if (q.topic.isNotEmpty) q.topic,
          context.t('type.${q.type.value}'),
          '${fmtNum(q.points)} ${context.t('points')}',
        ].join(' · ')),
        onTap: () => _edit(subjects, q),
        trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(q)),
      );

  @override
  Widget build(BuildContext context) {
    return AsyncView<(List<Subject>, List<Question>)>(
      key: ValueKey((_subjectId, _grade, _version)),
      load: () async => (await backend.subjects(), await backend.questions(subjectId: _subjectId, grade: _grade)),
      builder: (context, data, _) {
        final (subjects, all) = data;
        final names = {for (final s in subjects) s.id: subjectName(context, s.code, s.name)};
        final s = _search.toLowerCase();
        final questions = s.isEmpty
            ? all
            : all.where((q) => q.body.toLowerCase().contains(s) || q.topic.toLowerCase().contains(s)).toList();

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
              onPressed: () => _edit(subjects), icon: const Icon(Icons.add), label: Text(context.t('newQuestion'))),
          // Built lazily: the bank holds more than a thousand questions.
          body: ListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: questions.length + 1,
            itemBuilder: (context, index) {
              if (index > 0) return _tile(questions[index - 1], subjects, names);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
                      for (final s in subjects)
                        DropdownMenuItem(value: s.id, child: Text(subjectName(context, s.code, s.name))),
                    ],
                    onChanged: (v) => setState(() => _subjectId = v),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<int?>(
                    initialValue: _grade,
                    decoration: InputDecoration(labelText: context.t('grade')),
                    items: [
                      DropdownMenuItem(value: null, child: Text(context.t('allGrades'))),
                      for (final g in grades) DropdownMenuItem(value: g, child: Text(context.t('gradeN', {'n': g}))),
                    ],
                    onChanged: (v) => setState(() => _grade = v),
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(context.t('questionCount', {'n': questions.length})),
            ),
            if (questions.isEmpty) const SizedBox(height: 200, child: EmptyState()),
              ]);
            },
          ),
        );
      },
    );
  }
}
