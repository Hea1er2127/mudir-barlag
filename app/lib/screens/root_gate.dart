import 'package:material_ui/material_ui.dart';

import '../services/backend.dart';
import 'admin/admin_home.dart';
import 'login_screen.dart';
import 'student/student_home.dart';

/// Connects to the exam server, then shows the right screen: server address,
/// first admin setup, sign in, or the admin or student panel.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  bool _connecting = true;
  bool _unreachable = false;
  bool _askAddress = false;
  bool _passwordChosen = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    setState(() => _connecting = true);
    try {
      await backend.init();
      _unreachable = false;
    } catch (_) {
      _unreachable = true;
    }
    if (mounted) setState(() => _connecting = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_connecting) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return ListenableBuilder(
      listenable: backend,
      builder: (context, _) {
        final noServer = backend.serverUrl == null || _unreachable;
        if (noServer && (!canScan || _askAddress)) {
          return ServerScreen(
            unreachable: _unreachable,
            onConnected: () => setState(() {
              // Asked for the address on the way to a password sign-in.
              _passwordChosen = _askAddress || _passwordChosen;
              _unreachable = _askAddress = false;
            }),
          );
        }
        if (!noServer && backend.needsSetup) return const SetupScreen();
        final user = backend.currentUser;
        if (user == null) {
          return LoginScreen(
            unreachable: _unreachable,
            startWithPassword: _passwordChosen,
            onChangeServer: () => setState(() => _unreachable = _askAddress = true),
            onSignedIn: () => setState(() => _unreachable = _askAddress = false),
          );
        }
        return user.role == 'admin' ? const AdminHome() : const StudentHome();
      },
    );
  }
}
