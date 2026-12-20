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
        if (backend.serverUrl == null || _unreachable) {
          return ServerScreen(
            unreachable: _unreachable,
            onConnected: () => setState(() => _unreachable = false),
          );
        }
        if (backend.needsSetup) return const SetupScreen();
        final user = backend.currentUser;
        if (user == null) return LoginScreen(onChangeServer: () => setState(() => _unreachable = true));
        return user.role == 'admin' ? const AdminHome() : const StudentHome();
      },
    );
  }
}
