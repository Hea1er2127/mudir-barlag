import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/excel_service.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';
import 'cards_dialog.dart';

final _usernamePattern = RegExp(r'^[a-z0-9._-]{3,32}$');

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key, required this.schoolClass});
  final SchoolClass schoolClass;

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  int _version = 0;
  bool _busy = false;

  void _reload() => setState(() => _version++);

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report(Map<String, String> failed, int total) async {
    if (!mounted) return;
    showInfo(context, context.t('importDone', {'ok': total - failed.length, 'failed': failed.length}));
    if (failed.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          content: SingleChildScrollView(
            child: Text(c.t('importFailedRows', {
              'list': failed.entries.map((e) => '\n• ${e.key}: ${e.value}').join(),
            })),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(c.t('close')))],
        ),
      );
    }
  }

  Future<void> _add() async {
    final s = await showDialog<({String fullName, String username, String password})>(
      context: context,
      builder: (_) => const _StudentDialog(),
    );
    if (s == null) return;
    await _run(() async {
      final failed = await backend.createStudents(widget.schoolClass.id, [s]);
      await _report(failed, 1);
    });
    _reload();
  }

  Future<void> _import() async {
    final ok = await confirmDialog(context, context.t('importHint'), okLabel: context.t('importStudents'));
    if (!ok) return;
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (picked.isEmpty) return;
    await _run(() async {
      final bytes = await picked.first.readAsBytes();
      final list = ExcelService.readStudents(bytes);
      final failed = await backend.createStudents(widget.schoolClass.id, list);
      await _report(failed, list.length);
    });
    _reload();
  }

  Future<void> _rename(Student s) async {
    final name = await promptText(context, title: context.t('edit'), label: context.t('fullName'), initial: s.fullName);
    if (name == null || name.isEmpty) return;
    await _run(() => backend.updateStudent(s.id, name));
    _reload();
  }

  Future<void> _resetPassword(Student s) async {
    final pass = await promptText(context, title: s.fullName, label: context.t('newPassword'));
    if (pass == null) return;
    if (pass.length < 6) {
      if (mounted) showInfo(context, context.t('passwordRule'));
      return;
    }
    await _run(() async {
      await backend.resetPassword(s.id, pass);
      if (mounted) showInfo(context, context.t('passwordChanged'));
    });
  }

  Future<void> _newCard(Student s) async {
    final ok = await confirmDialog(context, context.t('newCardConfirm', {'name': s.fullName}),
        okLabel: context.t('newCard'));
    if (!ok) return;
    await _run(() async {
      await backend.newQr(s.id);
      if (mounted) showInfo(context, context.t('newCardDone'));
    });
  }

  Future<void> _delete(Student s) async {
    if (!await confirmDialog(context, context.t('confirmDelete', {'name': s.fullName}))) return;
    await _run(() => backend.deleteStudent(s.id));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.schoolClass.name} · ${context.t('students')}'),
        actions: [
          IconButton(
              tooltip: context.t('printCards'),
              icon: const Icon(Icons.qr_code_2),
              onPressed: _busy ? null : () => printCards(context, widget.schoolClass)),
          IconButton(
              tooltip: context.t('importStudents'), icon: const Icon(Icons.upload_file), onPressed: _busy ? null : _import),
        ],
        bottom: _busy ? const PreferredSize(preferredSize: Size.fromHeight(4), child: LinearProgressIndicator()) : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _add, icon: const Icon(Icons.person_add), label: Text(context.t('addStudent'))),
      body: AsyncView<List<Student>>(
        key: ValueKey(_version),
        load: () => backend.students(widget.schoolClass.id),
        builder: (context, students, _) => students.isEmpty
            ? const EmptyState()
            : ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                for (final s in students)
                  ListTile(
                    leading: const Icon(Icons.person),
                    title: Text(s.fullName),
                    subtitle: Text(s.username),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) => switch (v) {
                        'edit' => _rename(s),
                        'password' => _resetPassword(s),
                        'card' => printCards(context, widget.schoolClass, userId: s.id),
                        'newCard' => _newCard(s),
                        _ => _delete(s),
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'edit', child: Text(context.t('edit'))),
                        PopupMenuItem(value: 'password', child: Text(context.t('resetPassword'))),
                        PopupMenuItem(value: 'card', child: Text(context.t('printCard'))),
                        PopupMenuItem(value: 'newCard', child: Text(context.t('newCard'))),
                        PopupMenuItem(value: 'delete', child: Text(context.t('delete'))),
                      ],
                    ),
                  ),
              ]),
      ),
    );
  }
}

class _StudentDialog extends StatefulWidget {
  const _StudentDialog();

  @override
  State<_StudentDialog> createState() => _StudentDialogState();
}

class _StudentDialogState extends State<_StudentDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t('addStudent')),
      content: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            controller: _name,
            decoration: InputDecoration(labelText: context.t('fullName')),
            validator: (v) => v!.trim().isEmpty ? context.t('required') : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _user,
            autocorrect: false,
            decoration: InputDecoration(labelText: context.t('username'), helperText: context.t('usernameRule')),
            validator: (v) => _usernamePattern.hasMatch(v!.trim().toLowerCase()) ? null : context.t('usernameRule'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _pass,
            decoration: InputDecoration(labelText: context.t('password')),
            validator: (v) => v!.length < 6 ? context.t('passwordRule') : null,
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, (
              fullName: _name.text.trim(),
              username: _user.text.trim().toLowerCase(),
              password: _pass.text,
            ));
          },
          child: Text(context.t('save')),
        ),
      ],
    );
  }
}
