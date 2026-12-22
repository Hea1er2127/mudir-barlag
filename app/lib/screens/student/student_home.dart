import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';
import 'exam_screen.dart';
import 'review_screen.dart';

class StudentHome extends StatefulWidget {
  const StudentHome({super.key});

  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  int _version = 0;

  void _reload() => setState(() => _version++);

  Future<void> _open(StudentExam e) async {
    if (e.status == 'available') {
      final ok = await confirmDialog(context, context.t('startConfirm', {'n': e.durationMinutes}),
          okLabel: context.t('startExam'));
      if (!ok || !mounted) return;
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ExamScreen(examId: e.examId)));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('myExams')),
        actions: [
          const AppBarSettings(),
          IconButton(tooltip: context.t('signOut'), icon: const Icon(Icons.logout), onPressed: backend.signOut),
        ],
      ),
      body: AsyncView<List<StudentExam>>(
        key: ValueKey(_version),
        load: backend.studentExams,
        builder: (context, exams, _) => exams.isEmpty
            ? const EmptyState()
            : ListView(padding: const EdgeInsets.all(12), children: [
                for (final e in exams) _ExamCard(exam: e, onOpen: () => _open(e)),
              ]),
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.exam, required this.onOpen});

  final StudentExam exam;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final e = exam;
    final scheme = Theme.of(context).colorScheme;
    final color = switch (e.status) {
      'available' || 'in_progress' => scheme.primary,
      'missed' => scheme.error,
      _ => scheme.outline,
    };

    Widget? action;
    if (e.status == 'available') {
      action = FilledButton(onPressed: onOpen, child: Text(context.t('startExam')));
    } else if (e.status == 'in_progress') {
      action = FilledButton(onPressed: onOpen, child: Text(context.t('continueExam')));
    } else if (e.status == 'finished' && e.resultsReleased && e.attemptId != null) {
      action = OutlinedButton(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => ReviewScreen(attemptId: e.attemptId!))),
        child: Text(context.t('viewResults')),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(e.title, style: Theme.of(context).textTheme.titleMedium)),
            Chip(
              label: Text(context.t('status.${e.status}')),
              labelStyle: TextStyle(color: color),
              side: BorderSide(color: color),
            ),
          ]),
          Text('${subjectNames(context, e.subjects)} · ${context.t('questionCount', {'n': e.questionCount})} · '
              '${context.t('minutes', {'n': e.durationMinutes})}'),
          const SizedBox(height: 4),
          Text(e.status == 'upcoming'
              ? context.t('opensAt', {'date': dateTimeFormat.format(e.startsAt)})
              : context.t('closesAt', {'date': dateTimeFormat.format(e.endsAt)})),
          if (e.status == 'finished') ...[
            const SizedBox(height: 8),
            Text(
              e.score != null
                  ? '${context.t('score')}: ${fmtNum(e.score!)} / ${fmtNum(e.maxScore ?? 0)}'
                  : context.t('resultsNotReleased'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ]),
      ),
    );
  }
}
