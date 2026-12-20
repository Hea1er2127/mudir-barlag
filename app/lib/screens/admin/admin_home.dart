import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/backend.dart';
import '../../widgets/common.dart';
import 'classes_screen.dart';
import 'exams_screen.dart';
import 'questions_screen.dart';
import 'subjects_screen.dart';

/// Admin panel: side rail on wide screens (web, tablets), bottom bar on phones.
class AdminHome extends StatefulWidget {
  const AdminHome({super.key});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (Icons.event_note, context.t('exams'), const ExamsScreen()),
      (Icons.quiz, context.t('questionBank'), const QuestionsScreen()),
      (Icons.groups, context.t('classes'), const ClassesScreen()),
      (Icons.menu_book, context.t('subjects'), const SubjectsScreen()),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final body = IndexedStack(index: _tab, children: [for (final t in tabs) t.$3]);

    return Scaffold(
      appBar: AppBar(
        title: Text('${context.t('adminPanel')} · ${tabs[_tab].$2}'),
        actions: [
          const LanguageButton(),
          IconButton(tooltip: context.t('signOut'), icon: const Icon(Icons.logout), onPressed: backend.signOut),
        ],
      ),
      body: wide
          ? Row(children: [
              NavigationRail(
                selectedIndex: _tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final t in tabs) NavigationRailDestination(icon: Icon(t.$1), label: Text(t.$2)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ])
          : body,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [for (final t in tabs) NavigationDestination(icon: Icon(t.$1), label: t.$2)],
            ),
    );
  }
}
