import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../main.dart' show prefs;
import '../../models.dart';
import '../../services/answer_store.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';

/// Taking an exam: one question at a time, a countdown, and answers saved as
/// soon as they change. Answers are also kept on the phone, so a lost
/// connection or a closed app loses nothing, and reopening resumes.
class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key, required this.examId});
  final String examId;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

enum _SaveState { saved, saving, offline }

class _ExamScreenState extends State<ExamScreen> {
  String? _error;
  bool _loading = true;
  bool _finished = false;
  String? _finishMessage;

  late String _attemptId;
  late String _title;
  late DateTime _deadline;
  Duration _clockOffset = Duration.zero; // server time minus phone time
  List<ExamQuestion> _questions = [];
  final Map<String, TextEditingController> _textControllers = {};
  late AnswerStore _store;

  int _index = 0;
  _SaveState _saveState = _SaveState.saved;
  Timer? _ticker;
  Timer? _debounce;
  Timer? _retry;
  bool _syncing = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _debounce?.cancel();
    _retry?.cancel();
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  DateTime get _serverNow => DateTime.now().add(_clockOffset);
  Duration get _remaining => _deadline.difference(_serverNow);

  Future<void> _start() async {
    try {
      final res = await backend.startAttempt(widget.examId);
      _attemptId = res['attempt_id'] as String;
      _title = res['title'] as String;
      _deadline = DateTime.parse(res['deadline'] as String);
      _clockOffset = DateTime.parse(res['server_now'] as String).difference(DateTime.now());
      _questions = (res['questions'] as List).cast<Map<String, dynamic>>().map(ExamQuestion.fromJson).toList();
      _store = AnswerStore(prefs, _attemptId);

      // Answers saved on this phone but not yet on the server win.
      final pending = _store.pending();
      for (final q in _questions) {
        if (pending.containsKey(q.id)) q.answer = pending[q.id];
        if (q.type == QuestionType.short) {
          _textControllers[q.id] = TextEditingController(text: (q.answer as String?) ?? '');
        }
      }
      if (pending.isNotEmpty) unawaited(_sync());

      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_remaining <= Duration.zero) {
          _submit(auto: true);
        } else {
          setState(() {});
        }
      });
      _retry = Timer.periodic(const Duration(seconds: 10), (_) {
        if (_store.pending().isNotEmpty) _sync();
      });
    } on ExamStatusException catch (e) {
      if (mounted) _error = context.t('err.${e.code}');
    } catch (e) {
      if (mounted) _error = context.t('errorGeneric', {'error': e});
    }
    if (mounted) setState(() => _loading = false);
  }

  void _answer(ExamQuestion q, Object? value) {
    // A picked option is final; written answers can be edited.
    if (_finished || (q.type != QuestionType.short && q.answer != null)) return;
    setState(() => q.answer = value);
    _store.put(q.id, value);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), _sync);
  }

  Future<void> _sync() async {
    if (_syncing || _finished) return;
    final pending = _store.pending();
    if (pending.isEmpty) return;
    _syncing = true;
    if (mounted) setState(() => _saveState = _SaveState.saving);
    try {
      final status = await backend.saveAnswers(_attemptId, pending);
      await _store.confirm(pending);
      if (status != 'ok') {
        if (mounted) _finish(context.t(status == 'time_over' ? 'timeOver' : 'submitted'));
      } else if (mounted) {
        setState(() => _saveState = _store.pending().isEmpty ? _SaveState.saved : _SaveState.saving);
      }
    } catch (_) {
      if (mounted) setState(() => _saveState = _SaveState.offline);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _submit({bool auto = false}) async {
    if (_submitting || _finished) return;
    if (!auto) {
      final unanswered = _questions.where(_isUnanswered).length;
      final text = [
        context.t('submitConfirm'),
        if (unanswered > 0) context.t('unanswered', {'n': unanswered}),
      ].join('\n\n');
      if (!await confirmDialog(context, text, okLabel: context.t('submit'))) return;
    }
    _submitting = true;
    _ticker?.cancel();
    final pending = _store.pending();
    // Keep trying: the answers are on the phone, and the server also closes
    // the attempt by itself once the time is over.
    while (mounted) {
      try {
        await backend.submitAttempt(_attemptId, pending);
        await _store.clear();
        break;
      } catch (_) {
        if (mounted) setState(() => _saveState = _SaveState.offline);
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }
    if (mounted) _finish(context.t(auto ? 'timeOver' : 'submitted'));
  }

  void _finish(String message) {
    _ticker?.cancel();
    _retry?.cancel();
    setState(() {
      _finished = true;
      _finishMessage = message;
    });
  }

  bool _isUnanswered(ExamQuestion q) =>
      q.answer == null || (q.answer is String && (q.answer as String).trim().isEmpty);

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_error != null || _finished) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(_finished ? Icons.check_circle : Icons.info_outline,
                  size: 64, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text(_finishMessage ?? _error!, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(onPressed: () => Navigator.pop(context), child: Text(context.t('close'))),
            ]),
          ),
        ),
      );
    }

    final q = _questions[_index];
    final r = _remaining.isNegative ? Duration.zero : _remaining;
    final clock = '${r.inMinutes.toString().padLeft(2, '0')}:${(r.inSeconds % 60).toString().padLeft(2, '0')}';
    final lowTime = r.inMinutes < 5;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_title, overflow: TextOverflow.ellipsis),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(children: [
              Icon(Icons.timer, color: lowTime ? scheme.error : null),
              const SizedBox(width: 4),
              Text(clock,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: lowTime ? scheme.error : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      )),
            ]),
          ),
        ],
      ),
      body: Column(children: [
        if (_saveState == _SaveState.offline)
          MaterialBanner(
            content: Text(context.t('offline')),
            leading: const Icon(Icons.cloud_off),
            actions: [TextButton(onPressed: _sync, child: Text(context.t('retry')))],
          ),
        _QuestionStrip(
          count: _questions.length,
          current: _index,
          answered: [for (final q in _questions) !_isUnanswered(q)],
          onTap: (i) => setState(() => _index = i),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(
                child: Text(context.t('questionOf', {'n': _index + 1, 'total': _questions.length}),
                    style: Theme.of(context).textTheme.labelLarge),
              ),
              Text('${fmtNum(q.points)} ${context.t('points')}', style: Theme.of(context).textTheme.labelLarge),
            ]),
            const SizedBox(height: 4),
            Text(subjectName(context, q.subjectCode, q.subjectName),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(color: scheme.primary)),
            const SizedBox(height: 8),
            Text(q.body, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            ..._answerWidgets(q),
            if (q.type != QuestionType.short)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Icon(q.answer == null ? Icons.info_outline : Icons.lock, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(context.t('answerLocked'), style: Theme.of(context).textTheme.bodySmall)),
                ]),
              ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(children: [
              OutlinedButton(
                onPressed: _index == 0 ? null : () => setState(() => _index--),
                child: Text(context.t('previous')),
              ),
              Expanded(
                child: Text(
                  context.t(switch (_saveState) {
                    _SaveState.saved => 'saved',
                    _SaveState.saving => 'saving',
                    _SaveState.offline => 'offline',
                  }),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (_index < _questions.length - 1)
                FilledButton(onPressed: () => setState(() => _index++), child: Text(context.t('next')))
              else
                FilledButton(onPressed: _submitting ? null : _submit, child: Text(context.t('submit'))),
            ]),
          ),
        ),
      ]),
    );
  }

  List<Widget> _answerWidgets(ExamQuestion q) {
    switch (q.type) {
      case QuestionType.single:
        return [
          RadioGroup<int>(
            groupValue: (q.answer as num?)?.toInt(),
            onChanged: (v) => _answer(q, v),
            child: Column(children: [
              for (final (i, text) in q.options)
                Card(
                  child: RadioListTile<int>(value: i, title: Text(text)),
                ),
            ]),
          ),
        ];
      case QuestionType.trueFalse:
        return [
          RadioGroup<bool>(
            groupValue: q.answer as bool?,
            onChanged: (v) => _answer(q, v),
            child: Column(children: [
              Card(child: RadioListTile<bool>(value: true, title: Text(context.t('true')))),
              Card(child: RadioListTile<bool>(value: false, title: Text(context.t('false')))),
            ]),
          ),
        ];
      case QuestionType.short:
        return [
          TextField(
            key: ValueKey(q.id),
            controller: _textControllers[q.id],
            decoration: InputDecoration(hintText: context.t('typeAnswer')),
            onChanged: (v) => _answer(q, v),
          ),
        ];
    }
  }
}

/// Numbered buttons to jump between questions; answered ones are filled.
class _QuestionStrip extends StatelessWidget {
  const _QuestionStrip({required this.count, required this.current, required this.answered, required this.onTap});

  final int count;
  final int current;
  final List<bool> answered;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final selected = i == current;
          return InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onTap(i),
            child: Container(
              width: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: answered[i] ? scheme.primaryContainer : null,
                border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
              ),
              child: Text('${i + 1}'),
            ),
          );
        },
      ),
    );
  }
}
