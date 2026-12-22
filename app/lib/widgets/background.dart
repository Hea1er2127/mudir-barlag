import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';

enum AppBackground { school, white, black }

/// Holds the chosen background and remembers it on this device.
class BackgroundController extends ChangeNotifier {
  BackgroundController(this._prefs) {
    final saved = _prefs.getString(_key);
    _current = AppBackground.values.firstWhere((b) => b.name == saved, orElse: () => AppBackground.school);
  }

  static const _key = 'background';
  final SharedPreferences _prefs;
  late AppBackground _current;

  AppBackground get current => _current;

  void select(AppBackground b) {
    if (b == _current) return;
    _current = b;
    _prefs.setString(_key, b.name);
    notifyListeners();
  }

  ThemeData theme() {
    final dark = _current == AppBackground.black;
    final scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B6E5A), brightness: dark ? Brightness.dark : Brightness.light);
    final school = _current == AppBackground.school;
    final page = dark ? Colors.black : Colors.white;
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: school ? Colors.transparent : page,
      appBarTheme: AppBarTheme(backgroundColor: school ? Colors.transparent : page, scrolledUnderElevation: 0),
      navigationRailTheme: NavigationRailThemeData(backgroundColor: school ? Colors.transparent : page),
      cardTheme: school ? const CardThemeData(color: Colors.white) : null,
      inputDecorationTheme: InputDecorationTheme(border: const OutlineInputBorder(), filled: school, fillColor: Colors.white),
      // Each page paints its own background, so pages never show through
      // each other while one slides over the other.
      pageTransitionsTheme: PageTransitionsTheme(builders: {
        for (final p in TargetPlatform.values) p: _BackgroundTransitions(_current),
      }),
    );
  }
}

class BackgroundScope extends InheritedNotifier<BackgroundController> {
  const BackgroundScope({super.key, required BackgroundController controller, required super.child})
      : super(notifier: controller);

  static BackgroundController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BackgroundScope>()!.notifier!;
}

class BackgroundButton extends StatelessWidget {
  const BackgroundButton({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = BackgroundScope.of(context);
    return PopupMenuButton<AppBackground>(
      tooltip: context.t('background'),
      icon: const Icon(Icons.wallpaper),
      onSelected: controller.select,
      itemBuilder: (_) => [
        for (final b in AppBackground.values)
          CheckedPopupMenuItem(value: b, checked: b == controller.current, child: Text(context.t('bg.${b.name}'))),
      ],
    );
  }
}

class _BackgroundTransitions extends PageTransitionsBuilder {
  const _BackgroundTransitions(this.background);
  final AppBackground background;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    final page = background == AppBackground.school
        ? CustomPaint(painter: const SchoolPainter(), child: child)
        : ColoredBox(color: background == AppBackground.black ? Colors.black : Colors.white, child: child);
    return const FadeForwardsPageTransitionsBuilder()
        .buildTransitions(route, context, animation, secondaryAnimation, page);
  }
}

/// A squared school notebook page with a margin line and a few faint drawings.
class SchoolPainter extends CustomPainter {
  const SchoolPainter();

  // Where each drawing sits, as fractions of the page.
  static const _doodles = [
    (Icons.menu_book, 0.86, 0.14, 0.30),
    (Icons.calculate, 0.10, 0.30, -0.25),
    (Icons.public, 0.80, 0.44, 0.0),
    (Icons.straighten, 0.18, 0.56, -0.60),
    (Icons.science, 0.88, 0.70, 0.20),
    (Icons.edit, 0.12, 0.82, 0.0),
    (Icons.school, 0.62, 0.92, -0.15),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFBFAF2));
    final grid = Paint()
      ..color = const Color(0x1F2F6FB0)
      ..strokeWidth = 1;
    const cell = 24.0;
    for (var x = cell; x < size.width; x += cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = cell; y < size.height; y += cell) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawLine(
        const Offset(10, 0),
        Offset(10, size.height),
        Paint()
          ..color = const Color(0x66D64545)
          ..strokeWidth = 1.5);

    for (final (icon, fx, fy, turn) in _doodles) {
      final text = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: 64, color: const Color(0x1C1B6E5A)),
        ),
      )..layout();
      canvas.save();
      canvas.translate(size.width * fx, size.height * fy);
      canvas.rotate(turn);
      text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
      canvas.restore();
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(SchoolPainter oldDelegate) => false;
}
