import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';

/// Create or edit an exam: details, classes, time window and questions.
/// Pops `true` when saved.
class ExamEditor extends StatelessWidget {
  const ExamEditor({super.key, this.exam});
  final Exam? exam;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t(exam == null ? 'newExam' : 'editExam'))),
      body: AsyncView<(List<Subject>, List<SchoolClass>, List<Question>)>(
        load: () async => (await backend.subjects(), await backend.classes(), await backend.questions()),
        builder: (context, data, _) {
          final (subjects, classes, questions) = data;
          if (classes.isEmpty) {
            return ListView(padding: const EdgeInsets.all(24), children: [Text(context.t('newClass'))]);
          }
          return _ExamForm(exam: exam, subjects: subjects, classes: classes, questions: questions);
        },
      ),
    );
  }
}

class _ExamForm extends StatefulWidget {
  const _ExamForm({this.exam, required this.subjects, required this.classes, required this.questions});

  final Exam? exam;
  final List<Subject> subjects;
  final List<SchoolClass> classes;
  final List<Question> questions;

  @override
  State<_ExamForm> createState() => _ExamFormState();
}

class _ExamFormState extends State<_ExamForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.exam?.title);
  late final _duration = TextEditingController(text: '${widget.exam?.durationMinutes ?? 40}');
  late final Set<String> _subjectIds = {...?widget.exam?.subjects.map((s) => s.id)};
  late DateTime _startsAt = widget.exam?.startsAt ?? _tomorrowAt(9);
  late DateTime _endsAt = widget.exam?.endsAt ?? _tomorrowAt(15);
  late bool _shuffleQ = widget.exam?.shuffleQuestions ?? true;
  late bool _shuffleO = widget.exam?.shuffleOptions ?? true;
  late bool _published = widget.exam?.published ?? false;
  late bool _released = widget.exam?.resultsReleased ?? false;
  late final Set<String> _classIds = {...?widget.exam?.classIds};
  // Keeps the order questions were ticked in; that is the order when shuffling is off.
  late final List<String> _questionIds = [...?widget.exam?.questionIds];
  bool _saving = false;

  static DateTime _tomorrowAt(int hour) {
    final n = DateTime.now().add(const Duration(days: 1));
    return DateTime(n.year, n.month, n.day, hour);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    String? problem;
    if (!_endsAt.isAfter(_startsAt)) problem = 'endBeforeStart';
    if (_classIds.isEmpty) problem = 'pickClass';
    if (_mixedGrades) problem = 'mixedGrades';
    if (_questionIds.isEmpty) problem = 'pickQuestion';
    if (problem != null) return showInfo(context, context.t(problem));

    setState(() => _saving = true);
    try {
      await backend.saveExam(Exam(
        id: widget.exam?.id,
        title: _title.text.trim(),
        startsAt: _startsAt,
        endsAt: _endsAt,
        durationMinutes: int.parse(_duration.text),
        shuffleQuestions: _shuffleQ,
        shuffleOptions: _shuffleO,
        published: _published,
        resultsReleased: _released,
        classIds: _classIds.toList(),
        questionIds: _questionIds,
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Set<int> get _classGrades => {
        for (final c in widget.classes)
          if (_classIds.contains(c.id) && c.grade != null) c.grade!
      };
  bool get _mixedGrades => _classGrades.length > 1;

  /// Drops questions that no longer fit the classes' grade or the subjects.
  void _prune() {
    final grade = _classGrades.length == 1 ? _classGrades.first : null;
    final fits = {
      for (final q in widget.questions)
        if (_subjectIds.contains(q.subjectId) && (grade == null || q.grade == null || q.grade == grade)) q.id
    };
    _questionIds.removeWhere((id) => !fits.contains(id));
  }

  List<Widget> _subjectSections(BuildContext context, int grade) {
    return [
      for (final s in widget.subjects)
        if (_subjectIds.contains(s.id))
          Builder(builder: (context) {
            final list = widget.questions
                .where((q) => q.subjectId == s.id && (q.grade == null || q.grade == grade))
                .toList();
            final chosen = list.where((q) => _questionIds.contains(q.id)).length;
            return Card(
              child: ExpansionTile(
                key: PageStorageKey(s.id),
                title: Text(subjectName(context, s.code, s.name)),
                subtitle: Text('$chosen / ${list.length}'),
                children: [
                  if (list.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(context.t('noItems'))),
                  if (list.isNotEmpty)
                    CheckboxListTile(
                      title: Text(context.t('selectAll'), style: const TextStyle(fontWeight: FontWeight.bold)),
                      value: chosen == list.length,
                      onChanged: (v) => setState(() {
                        final ids = list.map((q) => q.id!).toList();
                        _questionIds.removeWhere(ids.contains);
                        if (v == true) _questionIds.addAll(ids);
                      }),
                    ),
                  for (final q in list)
                    CheckboxListTile(
                      value: _questionIds.contains(q.id),
                      onChanged: (v) =>
                          setState(() => v! ? _questionIds.add(q.id!) : _questionIds.remove(q.id)),
                      title: Text(q.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text([
                        if (q.topic.isNotEmpty) q.topic,
                        context.t('type.${q.type.value}'),
                        '${fmtNum(q.points)} ${context.t('points')}',
                      ].join(' · ')),
                    ),
                ],
              ),
            );
          }),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final grade = _classGrades.length == 1 ? _classGrades.first : null;
    final byId = {for (final q in widget.questions) q.id!: q};
    final totalPoints = _questionIds.fold<num>(0, (s, id) => s + (byId[id]?.points ?? 0));
    const gap = SizedBox(height: 16);
    final title = Theme.of(context).textTheme.titleMedium;

    return Form(
      key: _form,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: _title,
                decoration: InputDecoration(labelText: context.t('examTitle')),
                validator: (v) => v!.trim().isEmpty ? context.t('required') : null,
              ),
              gap,
              Wrap(spacing: 12, runSpacing: 12, children: [
                _DateField(
                    label: context.t('startsAt'), value: _startsAt, onChanged: (d) => setState(() => _startsAt = d)),
                _DateField(label: context.t('endsAt'), value: _endsAt, onChanged: (d) => setState(() => _endsAt = d)),
                SizedBox(
                  width: 200,
                  child: TextFormField(
                    controller: _duration,
                    decoration: InputDecoration(labelText: context.t('durationMinutes')),
                    keyboardType: TextInputType.number,
                    validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0 ? null : context.t('required'),
                  ),
                ),
              ]),
              gap,
              Text(context.t('examClasses'), style: title),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in widget.classes)
                  FilterChip(
                    label: Text(c.name),
                    selected: _classIds.contains(c.id),
                    // Only classes of one grade can share an exam.
                    onSelected: _classIds.contains(c.id) || grade == null || c.grade == null || c.grade == grade
                        ? (v) => setState(() {
                              v ? _classIds.add(c.id) : _classIds.remove(c.id);
                              _prune();
                            })
                        : null,
                  ),
              ]),
              gap,
              Text(context.t('examSubjects'), style: title),
              const SizedBox(height: 8),
              if (grade == null)
                Text(context.t('pickClassFirst'))
              else
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final s in widget.subjects)
                    if (s.taughtIn(grade) || _subjectIds.contains(s.id))
                      FilterChip(
                        label: Text(subjectName(context, s.code, s.name)),
                        selected: _subjectIds.contains(s.id),
                        onSelected: (v) => setState(() {
                          v ? _subjectIds.add(s.id) : _subjectIds.remove(s.id);
                          _prune();
                        }),
                      ),
                ]),
              gap,
              SwitchListTile(
                  title: Text(context.t('shuffleQuestions')),
                  value: _shuffleQ,
                  onChanged: (v) => setState(() => _shuffleQ = v)),
              SwitchListTile(
                  title: Text(context.t('shuffleOptions')),
                  value: _shuffleO,
                  onChanged: (v) => setState(() => _shuffleO = v)),
              SwitchListTile(
                  title: Text(context.t('published')),
                  value: _published,
                  onChanged: (v) => setState(() => _published = v)),
              SwitchListTile(
                  title: Text(context.t('resultsReleased')),
                  value: _released,
                  onChanged: (v) => setState(() => _released = v)),
              gap,
              Row(children: [
                Expanded(child: Text(context.t('selectQuestions'), style: title)),
                Text(context.t('selectedCount', {'n': _questionIds.length, 'points': fmtNum(totalPoints)})),
              ]),
              const SizedBox(height: 8),
              if (grade != null && _subjectIds.isEmpty) Text(context.t('pickSubject')),
              if (grade != null) ..._subjectSections(context, grade),
              gap,
              FilledButton(onPressed: _saving ? null : _save, child: Text(context.t('save'))),
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onChanged});

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: InkWell(
        onTap: () async {
          final d = await pickDateTime(context, value);
          if (d != null) onChanged(d);
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.calendar_month)),
          child: Text(dateTimeFormat.format(value)),
        ),
      ),
    );
  }
}
