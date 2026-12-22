import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../models.dart';
import '../services/backend.dart';
import 'background.dart';

final dateTimeFormat = DateFormat('dd.MM.yyyy HH:mm');

/// The name of a subject in the current language.
String subjectName(BuildContext context, String? code, String name) => code == null ? name : context.t('subj.$code');

/// Background and language pickers for app bars.
class AppBarSettings extends StatelessWidget {
  const AppBarSettings({super.key});

  @override
  Widget build(BuildContext context) => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [BackgroundButton(), LanguageButton()],
      );
}

/// Language picker for app bars.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = LanguageScope.of(context);
    return PopupMenuButton<AppLanguage>(
      tooltip: context.t('language'),
      icon: const Icon(Icons.translate),
      onSelected: controller.select,
      itemBuilder: (_) => [
        for (final l in appLanguages)
          CheckedPopupMenuItem(value: l, checked: l.code == controller.current.code, child: Text(l.nativeName)),
      ],
    );
  }
}

void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(context.t('errorGeneric', {'error': _describe(error)}))),
  );
}

void showInfo(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

String _describe(Object e) {
  if (e is OfflineException) return 'no connection to the exam server';
  final s = e.toString();
  return s.length > 200 ? '${s.substring(0, 200)}…' : s;
}

/// True when a delete failed because something else still uses the item.
bool isInUse(Object e) => e is BackendException && e.code == 'in_use';

Future<bool> confirmDialog(BuildContext context, String text, {String? okLabel}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(c.t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(okLabel ?? c.t('delete'))),
      ],
    ),
  );
  return ok ?? false;
}

/// Asks for one line of text. Returns null on cancel.
Future<String?> promptText(BuildContext context, {required String title, required String label, String initial = ''}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (v) => Navigator.pop(c, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(c.t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: Text(c.t('save'))),
      ],
    ),
  );
}

/// Loads data with [load] and shows a spinner, an error with retry, or [builder].
class AsyncView<T> extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future = widget.load();

  Future<void> _reload() async {
    final f = widget.load();
    setState(() => _future = f);
    await f.then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(context.t('errorGeneric', {'error': snap.error}), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: _reload, child: Text(context.t('retry'))),
              ]),
            ),
          );
        }
        return RefreshIndicator(onRefresh: _reload, child: widget.builder(context, snap.data as T, _reload));
      },
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key});

  @override
  Widget build(BuildContext context) => ListView(children: [
        const SizedBox(height: 80),
        Center(child: Text(context.t('noItems'), style: Theme.of(context).textTheme.bodyLarge)),
      ]);
}

/// Picks a date and time with the Material pickers.
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final d = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime.now().subtract(const Duration(days: 365)),
    lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
  );
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
  if (t == null) return null;
  return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}

/// Formats a score without needless decimals: 7, 7.5.
String fmtNum(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(1);

/// "A, B" list of subject names.
String subjectNames(BuildContext context, List<Subject> subjects) =>
    subjects.map((s) => subjectName(context, s.code, s.name)).join(', ');
