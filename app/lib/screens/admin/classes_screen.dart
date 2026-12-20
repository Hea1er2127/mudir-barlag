import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';
import 'students_screen.dart';

class ClassesScreen extends StatelessWidget {
  const ClassesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<SchoolClass>>(
      load: backend.classes,
      builder: (context, classes, reload) {
        Future<void> edit([SchoolClass? c]) async {
          final name = await promptText(context,
              title: context.t(c == null ? 'newClass' : 'edit'), label: context.t('className'), initial: c?.name ?? '');
          if (name == null || name.isEmpty) return;
          try {
            await backend.saveClass(c?.id, name);
            await reload();
          } catch (e) {
            if (context.mounted) showError(context, e);
          }
        }

        Future<void> delete(SchoolClass c) async {
          if (!await confirmDialog(context, context.t('confirmDelete', {'name': c.name}))) return;
          try {
            await backend.deleteClass(c.id);
            await reload();
          } catch (e) {
            if (context.mounted) showError(context, e);
          }
        }

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
              onPressed: edit, icon: const Icon(Icons.add), label: Text(context.t('newClass'))),
          body: classes.isEmpty
              ? const EmptyState()
              : ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                  for (final c in classes)
                    ListTile(
                      leading: const Icon(Icons.groups),
                      title: Text(c.name),
                      subtitle: Text(context.t('studentCount', {'n': c.studentCount})),
                      onTap: () async {
                        await Navigator.push(
                            context, MaterialPageRoute(builder: (_) => StudentsScreen(schoolClass: c)));
                        await reload();
                      },
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) => v == 'edit' ? edit(c) : delete(c),
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'edit', child: Text(context.t('edit'))),
                          PopupMenuItem(value: 'delete', child: Text(context.t('delete'))),
                        ],
                      ),
                    ),
                ]),
        );
      },
    );
  }
}
