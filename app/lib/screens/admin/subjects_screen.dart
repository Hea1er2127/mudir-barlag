import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';

class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Subject>>(
      load: backend.subjects,
      builder: (context, subjects, reload) {
        Future<void> edit([Subject? s]) async {
          final name = await promptText(context,
              title: context.t(s == null ? 'newSubject' : 'edit'), label: context.t('subjectName'), initial: s?.name ?? '');
          if (name == null || name.isEmpty) return;
          try {
            await backend.saveSubject(s?.id, name);
            await reload();
          } catch (e) {
            if (context.mounted) showError(context, e);
          }
        }

        Future<void> delete(Subject s) async {
          if (!await confirmDialog(context, context.t('confirmDelete', {'name': s.name}))) return;
          try {
            await backend.deleteSubject(s.id);
            await reload();
          } catch (e) {
            if (!context.mounted) return;
            isInUse(e) ? showInfo(context, context.t('subjectInUse')) : showError(context, e);
          }
        }

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: edit, icon: const Icon(Icons.add), label: Text(context.t('newSubject'))),
          body: subjects.isEmpty
              ? const EmptyState()
              : ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                  for (final s in subjects)
                    ListTile(
                      leading: const Icon(Icons.menu_book),
                      title: Text(s.name),
                      onTap: () => edit(s),
                      trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => delete(s)),
                    ),
                ]),
        );
      },
    );
  }
}
