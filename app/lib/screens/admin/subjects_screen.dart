import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';

/// The built-in subjects and the grades each one is taught in.
class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Subject>>(
      load: backend.subjects,
      builder: (context, subjects, _) => ListView(children: [
        for (final s in subjects)
          ListTile(
            leading: const Icon(Icons.menu_book),
            title: Text(subjectName(context, s.code, s.name)),
            subtitle: Text(context.t('gradesRange', {'from': s.fromGrade, 'to': s.toGrade})),
          ),
      ]),
    );
  }
}
