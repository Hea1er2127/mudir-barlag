import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';
import 'qr_screen.dart';
import 'students_screen.dart';

class ClassesScreen extends StatelessWidget {
  const ClassesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<SchoolClass>>(
      load: backend.classes,
      builder: (context, classes, reload) {
        Future<void> edit([SchoolClass? c]) async {
          final picked = await showDialog<(int, String)>(
              context: context, builder: (_) => _ClassDialog(initial: c));
          if (picked == null) return;
          try {
            await backend.saveClass(c?.id, picked.$1, picked.$2);
            await reload();
          } catch (e) {
            if (!context.mounted) return;
            e is BackendException && e.code == 'duplicate'
                ? showInfo(context, context.t('duplicateClass'))
                : showError(context, e);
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
                        onSelected: (v) => switch (v) {
                          'qr' => Navigator.push(context, MaterialPageRoute(builder: (_) => QrScreen(schoolClass: c))),
                          'edit' => edit(c),
                          _ => delete(c),
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'qr', child: Text(context.t('qrCards'))),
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

/// A class is picked, not typed: a grade and a letter.
class _ClassDialog extends StatefulWidget {
  const _ClassDialog({this.initial});
  final SchoolClass? initial;

  @override
  State<_ClassDialog> createState() => _ClassDialogState();
}

class _ClassDialogState extends State<_ClassDialog> {
  late int? _grade = widget.initial?.grade;
  late String? _letter = widget.initial?.letter;

  @override
  Widget build(BuildContext context) {
    Widget chips<T>(List<T> values, T? selected, ValueChanged<T> onPick) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in values)
              ChoiceChip(label: Text('$v'), selected: v == selected, onSelected: (_) => setState(() => onPick(v))),
          ],
        );

    return AlertDialog(
      title: Text(context.t(widget.initial == null ? 'newClass' : 'edit')),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('grade')),
            const SizedBox(height: 8),
            chips<int>(grades, _grade, (v) => _grade = v),
            const SizedBox(height: 16),
            Text(context.t('letter')),
            const SizedBox(height: 8),
            chips<String>(classLetters, _letter, (v) => _letter = v),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
        FilledButton(
          onPressed: _grade == null || _letter == null ? null : () => Navigator.pop(context, (_grade!, _letter!)),
          child: Text(context.t('save')),
        ),
      ],
    );
  }
}
