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
          if (subjects.isEmpty || classes.isEmpty) {
            return ListView(padding: const EdgeInsets.all(24), children: [
              Text('${context.t('subjects')}: ${subjects.length}, ${context.t('classes')}: ${classes.length}'),
              const SizedBox(height: 8),
              Text('${context.t('newSubject')} / ${context.t('newClass')}'),
            ]);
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
  late String _subjectId = widget.exam?.subjectId ?? widget.subjects.first.id;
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
    if (_questionIds.isEmpty) problem = 'pickQuestion';
    if (problem != null) return showInfo(context, context.t(problem));

    setState(() => _saving = true);
    try {
      await backend.saveExam(Exam(
        id: widget.exam?.id,
        title: _title.text.trim(),
        subjectId: _subjectId,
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

  @override
  Widget build(BuildContext context) {
    final subjectQuestions = widget.questions.where((q) => q.subjectId == _subjectId).toList();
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
              DropdownButtonFormField<String>(
                initialValue: _subjectId,
                decoration: InputDecoration(labelText: context.t('subject')),
                items: [for (final s in widget.subjects) DropdownMenuItem(value: s.id, child: Text(s.name))],
                onChanged: (v) => setState(() {
                  _subjectId = v!;
                  // Questions from another subject no longer fit.
                  _questionIds.removeWhere((id) => byId[id]?.subjectId != v);
                }),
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
                    onSelected: (v) => setState(() => v ? _classIds.add(c.id) : _classIds.remove(c.id)),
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
              if (subjectQuestions.isEmpty) Text(context.t('noItems')),
              for (final q in subjectQuestions)
                CheckboxListTile(
                  value: _questionIds.contains(q.id),
                  onChanged: (v) => setState(() => v! ? _questionIds.add(q.id!) : _questionIds.remove(q.id)),
                  title: Text(q.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text([
                    if (q.topic.isNotEmpty) q.topic,
                    context.t('type.${q.type.value}'),
                    '${fmtNum(q.points)} ${context.t('points')}',
                  ].join(' · ')),
                ),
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
