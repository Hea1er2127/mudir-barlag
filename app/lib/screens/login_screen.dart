import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../services/backend.dart';
import '../widgets/common.dart';
import 'scan_screen.dart';

/// QR sign-in needs the camera of a phone; browsers block it on a plain
/// local network.
bool get canScan =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Shared layout for the screens before signing in.
class _AuthPage extends StatelessWidget {
  const _AuthPage({required this.children, this.subtitle});
  final List<Widget> children;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(actions: const [AppBarSettings()]),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Icon(Icons.school, size: 64, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(context.t('appTitle'),
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(subtitle!, textAlign: TextAlign.center),
              ],
              const SizedBox(height: 32),
              ...children,
            ]),
          ),
        ),
      ),
    );
  }
}

/// Turns a server error code into a sentence for the user.
String authError(BuildContext context, Object e) {
  if (e is OfflineException) return context.t('cannotReachServer');
  final code = e is BackendException ? e.code : '$e';
  return switch (code) {
    'bad_login' => context.t('signInFailed'),
    'bad_username' => context.t('usernameRule'),
    'short_password' => context.t('passwordRule'),
    'username_taken' => context.t('usernameTaken'),
    'bad_qr' => context.t('badQr'),
    _ => context.t('errorGeneric', {'error': code}),
  };
}

Widget _busyButton(BuildContext context, {required bool busy, required String label, required VoidCallback onPressed}) =>
    FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(label),
    );

Widget _errorText(BuildContext context, String? error) => error == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      );

/// Asks for the exam server's address, e.g. 192.168.1.10.
class ServerScreen extends StatefulWidget {
  const ServerScreen({super.key, required this.unreachable, required this.onConnected});
  final bool unreachable;
  final VoidCallback onConnected;

  @override
  State<ServerScreen> createState() => _ServerScreenState();
}

class _ServerScreenState extends State<ServerScreen> {
  late final _address = TextEditingController(
      text: backend.serverUrl?.replaceFirst('http://', '').replaceFirst(':8080', '') ?? '');
  bool _busy = false;
  String? _error;

  Future<void> _connect() async {
    if (_address.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await backend.setServerUrl(_address.text);
      widget.onConnected();
    } catch (e) {
      if (mounted) setState(() => _error = context.t('cannotReachServer'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      subtitle: context.t('serverHint'),
      children: [
        TextField(
          controller: _address,
          autocorrect: false,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(labelText: context.t('serverAddress'), hintText: '192.168.1.10'),
          onSubmitted: (_) => _connect(),
        ),
        _errorText(context, _error ?? (widget.unreachable && backend.serverUrl != null ? context.t('cannotReachServer') : null)),
        const SizedBox(height: 24),
        _busyButton(context, busy: _busy, label: context.t('connect'), onPressed: _connect),
      ],
    );
  }
}

/// First run: creates the admin account.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await backend.setup(fullName: _name.text.trim(), username: _user.text.trim().toLowerCase(), password: _pass.text);
    } catch (e) {
      if (mounted) setState(() => _error = authError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      subtitle: context.t('setupHint'),
      children: [
        Form(
          key: _form,
          child: Column(children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: context.t('fullName')),
              validator: (v) => v!.trim().isEmpty ? context.t('required') : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _user,
              autocorrect: false,
              decoration: InputDecoration(labelText: context.t('username'), helperText: context.t('usernameRule')),
              validator: (v) =>
                  RegExp(r'^[a-z0-9._-]{3,32}$').hasMatch(v!.trim().toLowerCase()) ? null : context.t('usernameRule'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _pass,
              obscureText: true,
              decoration: InputDecoration(labelText: context.t('password')),
              validator: (v) => v!.length < 6 ? context.t('passwordRule') : null,
            ),
          ]),
        ),
        _errorText(context, _error),
        const SizedBox(height: 24),
        _busyButton(context, busy: _busy, label: context.t('createAdmin'), onPressed: _submit),
      ],
    );
  }
}

/// On phones the main way in is the QR card; username and password are the
/// second. The server may still be unknown: the card carries its address.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onChangeServer, required this.onSignedIn,
      this.unreachable = false, this.startWithPassword = false});
  final VoidCallback onChangeServer;
  final VoidCallback onSignedIn;
  final bool unreachable;
  final bool startWithPassword;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  late bool _showPassword = !canScan || widget.startWithPassword;
  String? _error;

  Future<void> _scan() async {
    final card = await Navigator.push<({String url, String token})>(
        context, MaterialPageRoute(builder: (_) => const ScanScreen()));
    if (card == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await backend.signInWithCard(card.url, card.token);
      widget.onSignedIn();
    } catch (e) {
      if (mounted) setState(() => _error = authError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _usePassword() {
    if (backend.serverUrl == null || widget.unreachable) {
      widget.onChangeServer();
    } else {
      setState(() => _showPassword = true);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await backend.signIn(_login.text, _password.text);
      widget.onSignedIn();
    } catch (e) {
      if (mounted) setState(() => _error = authError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? req(String? v) => (v == null || v.trim().isEmpty) ? context.t('required') : null;
    return _AuthPage(children: [
      if (canScan) ...[
        SizedBox(
          height: 64,
          child: FilledButton.icon(
            onPressed: _busy ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner, size: 32),
            label: Text(context.t('scanQr'), style: const TextStyle(fontSize: 18)),
          ),
        ),
        const SizedBox(height: 16),
        if (!_showPassword) ...[
          OutlinedButton(onPressed: _busy ? null : _usePassword, child: Text(context.t('passwordSignIn'))),
          _errorText(context, _error ?? (widget.unreachable && backend.serverUrl != null ? context.t('cannotReachServer') : null)),
        ],
      ],
      if (_showPassword) ...[
      Form(
        key: _form,
        child: Column(children: [
          TextFormField(
            controller: _login,
            decoration: InputDecoration(labelText: context.t('username')),
            autocorrect: false,
            validator: req,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _password,
            decoration: InputDecoration(labelText: context.t('password')),
            obscureText: true,
            validator: req,
            onFieldSubmitted: (_) => _submit(),
          ),
        ]),
      ),
      _errorText(context, _error),
      const SizedBox(height: 24),
      _busyButton(context, busy: _busy, label: context.t('signIn'), onPressed: _submit),
      ],
      const SizedBox(height: 8),
      if (_showPassword || backend.serverUrl != null)
      TextButton(
        onPressed: widget.onChangeServer,
        child: Text('${context.t('serverAddress')}: ${backend.serverUrl ?? ''}'),
      ),
    ]);
  }
}
