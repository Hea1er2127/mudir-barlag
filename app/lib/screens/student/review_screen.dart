import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';

/// After results are released: each question with the student's answer and the
/// correct one.
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key, required this.attemptId, this.studentName});
  final String attemptId;

  /// Shown to the admin, who can open any student's answers.
  final String? studentName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(studentName ?? context.t('results'))),
      body: AsyncView<Map<String, dynamic>>(
        load: () => backend.reviewAttempt(attemptId),
        builder: (context, data, _) {
          final questions = (data['questions'] as List).cast<Map<String, dynamic>>();
          final scheme = Theme.of(context).colorScheme;
          return ListView(padding: const EdgeInsets.all(12), children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                '${data['title']}\n${context.t('score')}: ${fmtNum(data['score'] as num)} / ${fmtNum(data['max_score'] as num)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (var i = 0; i < questions.length; i++)
              Builder(builder: (context) {
                final q = questions[i];
                final ok = q['is_correct'] as bool;
                return Card(
                  child: ListTile(
                    leading: Icon(ok ? Icons.check_circle : Icons.cancel, color: ok ? Colors.green : scheme.error),
                    title: Text('${i + 1}. ${q['body']}'),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const SizedBox(height: 4),
                      Text(context.t(studentName == null ? 'yourAnswer' : 'theirAnswer', {'answer': _show(context, q, q['answer'])})),
                      if (!ok) Text(context.t('correctAnswerIs', {'answer': _show(context, q, q['correct'])})),
                    ]),
                    trailing: Text('${fmtNum(q['points_awarded'] as num)}/${fmtNum(q['points'] as num)}'),
                  ),
                );
              }),
          ]);
        },
      ),
    );
  }

  static String _show(BuildContext context, Map<String, dynamic> q, Object? value) {
    if (value == null || (value is String && value.trim().isEmpty)) return context.t('noAnswer');
    switch (QuestionType.parse(q['type'] as String)) {
      case QuestionType.single:
        final options = q['options'] as List;
        final i = (value as num).toInt();
        return i < options.length ? '${options[i]}' : '?';
      case QuestionType.trueFalse:
        return context.t(value == true ? 'true' : 'false');
      case QuestionType.short:
        return value is List ? value.join(' / ') : '$value';
    }
  }
}
