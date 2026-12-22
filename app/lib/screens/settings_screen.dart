import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../services/backend.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';

/// The gear button that opens [SettingsScreen].
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: context.t('settings'),
        icon: const Icon(Icons.settings),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
      );
}

/// Background, language and text size for everyone; password and mark limits
/// for the admin; sign out.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final look = BackgroundScope.of(context);
    final language = LanguageScope.of(context);
    final user = backend.currentUser;
    final heading = Theme.of(context).textTheme.titleSmall;

    Widget choices<T>(String title, List<T> values, T selected, String Function(T) label, ValueChanged<T> onPick) =>
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: heading),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in values)
                  ChoiceChip(label: Text(label(v)), selected: v == selected, onSelected: (_) => onPick(v)),
              ]),
            ]),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(padding: const EdgeInsets.all(12), children: [
            choices<AppBackground>(context.t('background'), AppBackground.values, look.current,
                (b) => context.t('bg.${b.name}'), look.select),
            choices<AppLanguage>(context.t('language'), appLanguages,
                appLanguages.firstWhere((l) => l.code == language.current.code), (l) => l.nativeName, language.select),
            choices<AppTextSize>(context.t('textSize'), AppTextSize.values, look.textSize,
                (s) => context.t('text.${s.name}'), look.selectTextSize),
            if (user?.role == 'admin') ...[
              Card(
                child: ListTile(
                  leading: const Icon(Icons.key),
                  title: Text(context.t('changePassword')),
                  onTap: () => showDialog<void>(context: context, builder: (_) => const _PasswordDialog()),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.percent),
                  title: Text(context.t('markLimits')),
                  onTap: () => _editLimits(context),
                ),
              ),
            ],
            if (user != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(context.t('signOut')),
                  onTap: () {
                    Navigator.popUntil(context, (r) => r.isFirst);
                    backend.signOut();
                  },
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _editLimits(BuildContext context) async {
    try {
      final limits = await backend.markLimits();
      if (!context.mounted) return;
      await showDialog<void>(context: context, builder: (_) => _LimitsDialog(limits: limits));
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  String? _error;

  Future<void> _save() async {
    if (_new.text.length < 6) {
      setState(() => _error = context.t('passwordRule'));
      return;
    }
    try {
      await backend.changePassword(_old.text, _new.text);
      if (!mounted) return;
      showInfo(context, context.t('passwordChanged'));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      if (e is BackendException && e.code == 'wrong_password') {
        setState(() => _error = context.t('wrongPassword'));
      } else {
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('changePassword')),
        content: SizedBox(
          width: 320,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: _old,
                obscureText: true,
                decoration: InputDecoration(labelText: context.t('oldPassword'))),
            const SizedBox(height: 12),
            TextField(
              controller: _new,
              obscureText: true,
              decoration: InputDecoration(labelText: context.t('newPassword'), errorText: _error, errorMaxLines: 3),
              onSubmitted: (_) => _save(),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
          FilledButton(onPressed: _save, child: Text(context.t('save'))),
        ],
      );
}

class _LimitsDialog extends StatefulWidget {
  const _LimitsDialog({required this.limits});
  final MarkLimits limits;

  @override
  State<_LimitsDialog> createState() => _LimitsDialogState();
}

class _LimitsDialogState extends State<_LimitsDialog> {
  late final _fields = [
    for (final v in [widget.limits.five, widget.limits.four, widget.limits.three]) TextEditingController(text: '$v'),
  ];
  String? _error;

  Future<void> _save() async {
    final v = [for (final f in _fields) int.tryParse(f.text) ?? 0];
    if (!(100 >= v[0] && v[0] > v[1] && v[1] > v[2] && v[2] > 0)) {
      setState(() => _error = context.t('badLimits'));
      return;
    }
    try {
      await backend.saveMarkLimits((five: v[0], four: v[1], three: v[2]));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('markLimits')),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(context.t('markLimitsHint')),
              for (final (i, mark) in [5, 4, 3].indexed) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _fields[i],
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: context.t('markFrom', {'mark': mark}), suffixText: '%'),
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
          FilledButton(onPressed: _save, child: Text(context.t('save'))),
        ],
      );
}
