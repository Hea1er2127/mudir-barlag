import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';

/// Create or edit one question. Pops `true` when saved.
class QuestionEditor extends StatefulWidget {
  const QuestionEditor({super.key, required this.subjects, this.question, this.subjectId, this.grade});

  final List<Subject> subjects;
  final Question? question;
  final String? subjectId;
  final int? grade;

  @override
  State<QuestionEditor> createState() => _QuestionEditorState();
}

class _QuestionEditorState extends State<QuestionEditor> {
  final _form = GlobalKey<FormState>();
  late String _subjectId;
  int? _grade;
  late QuestionType _type;
  late final TextEditingController _body;
  late final TextEditingController _topic;
  late final TextEditingController _points;
  late final TextEditingController _accepted;
  late List<TextEditingController> _options;
  int _correctOption = 0;
  bool _correctBool = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final q = widget.question;
    _subjectId = q?.subjectId ?? widget.subjectId ?? widget.subjects.first.id;
    _grade = q == null ? widget.grade : q.grade;
    _type = q?.type ?? QuestionType.single;
    _body = TextEditingController(text: q?.body);
    _topic = TextEditingController(text: q?.topic);
    _points = TextEditingController(text: fmtNum(q?.points ?? 1));
    _options = [
      for (final o in (q?.type == QuestionType.single ? q!.options : ['', '', '', ''])) TextEditingController(text: o)
    ];
    _accepted = TextEditingController(
        text: q?.type == QuestionType.short ? (q!.correct as List).join('\n') : '');
    if (q?.type == QuestionType.single) _correctOption = (q!.correct as num).toInt();
    if (q?.type == QuestionType.trueFalse) _correctBool = q!.correct as bool;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final options = _options.map((c) => c.text.trim()).toList();
    Object correct;
    switch (_type) {
      case QuestionType.single:
        // Drop empty options, keeping track of where the correct one moved.
        final kept = <String>[];
        var newCorrect = -1;
        for (var i = 0; i < options.length; i++) {
          if (options[i].isEmpty) continue;
          if (i == _correctOption) newCorrect = kept.length;
          kept.add(options[i]);
        }
        if (kept.length < 2) return showInfo(context, context.t('needTwoOptions'));
        if (newCorrect < 0) return showInfo(context, context.t('pickCorrectOption'));
        options
          ..clear()
          ..addAll(kept);
        correct = newCorrect;
      case QuestionType.trueFalse:
        options.clear();
        correct = _correctBool;
      case QuestionType.short:
        options.clear();
        correct = _accepted.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    }

    setState(() => _saving = true);
    try {
      await backend.saveQuestion(Question(
        id: widget.question?.id,
        subjectId: _subjectId,
        grade: _grade,
        topic: _topic.text.trim(),
        type: _type,
        body: _body.text.trim(),
        options: options,
        correct: correct,
        points: num.parse(_points.text.replaceAll(',', '.')),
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
    String? req(String? v) => (v == null || v.trim().isEmpty) ? context.t('required') : null;
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(widget.question == null ? 'newQuestion' : 'editQuestion')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(onPressed: _saving ? null : _save, child: Text(context.t('save'))),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                DropdownButtonFormField<String>(
                  initialValue: _subjectId,
                  decoration: InputDecoration(labelText: context.t('subject')),
                  items: [
                    for (final s in widget.subjects)
                      DropdownMenuItem(value: s.id, child: Text(subjectName(context, s.code, s.name)))
                  ],
                  onChanged: (v) => setState(() => _subjectId = v!),
                ),
                gap,
                DropdownButtonFormField<int?>(
                  initialValue: _grade,
                  decoration: InputDecoration(labelText: context.t('grade')),
                  items: [
                    DropdownMenuItem(value: null, child: Text(context.t('anyGrade'))),
                    for (final g in grades) DropdownMenuItem(value: g, child: Text(context.t('gradeN', {'n': g}))),
                  ],
                  onChanged: (v) => setState(() => _grade = v),
                ),
                gap,
                TextFormField(controller: _topic, decoration: InputDecoration(labelText: context.t('topic'))),
                gap,
                SegmentedButton<QuestionType>(
                  segments: [
                    for (final t in QuestionType.values)
                      ButtonSegment(value: t, label: Text(context.t('type.${t.value}'))),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                gap,
                TextFormField(
                  controller: _body,
                  decoration: InputDecoration(labelText: context.t('questionText')),
                  minLines: 2,
                  maxLines: 8,
                  validator: req,
                ),
                gap,
                ..._answerFields(context),
                gap,
                SizedBox(
                  width: 160,
                  child: TextFormField(
                    controller: _points,
                    decoration: InputDecoration(labelText: context.t('points')),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      final n = num.tryParse((v ?? '').replaceAll(',', '.'));
                      return (n == null || n <= 0) ? context.t('required') : null;
                    },
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  List<Widget> _answerFields(BuildContext context) {
    switch (_type) {
      case QuestionType.single:
        return [
          Text(context.t('pickCorrectOption'), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          RadioGroup<int>(
            groupValue: _correctOption,
            onChanged: (v) => setState(() => _correctOption = v!),
            child: Column(children: [
              for (var i = 0; i < _options.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Radio<int>(value: i),
                    Expanded(
                      child: TextFormField(
                        controller: _options[i],
                        decoration: InputDecoration(labelText: context.t('option', {'n': i + 1})),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: _options.length <= 2
                          ? null
                          : () => setState(() {
                                _options.removeAt(i);
                                if (_correctOption >= _options.length) _correctOption = 0;
                              }),
                    ),
                  ]),
                ),
            ]),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _options.add(TextEditingController())),
              icon: const Icon(Icons.add),
              label: Text(context.t('addOption')),
            ),
          ),
        ];
      case QuestionType.trueFalse:
        return [
          Text(context.t('correctAnswer'), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(context.t('true'))),
              ButtonSegment(value: false, label: Text(context.t('false'))),
            ],
            selected: {_correctBool},
            onSelectionChanged: (s) => setState(() => _correctBool = s.first),
          ),
        ];
      case QuestionType.short:
        return [
          TextFormField(
            controller: _accepted,
            decoration: InputDecoration(
                labelText: context.t('acceptedAnswers'), helperText: context.t('acceptedAnswersHint')),
            minLines: 2,
            maxLines: 6,
            validator: (v) => (v ?? '').trim().isEmpty ? context.t('required') : null,
          ),
        ];
    }
  }
}
