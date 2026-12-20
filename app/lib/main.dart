import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/l10n.dart';
import 'screens/root_gate.dart';
import 'services/backend.dart';
import 'services/http_backend.dart';

late final SharedPreferences prefs;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  // The school exam server on the local network. To use another kind of
  // backend later, set a different ExamBackend here.
  backend = HttpBackend(prefs);
  runApp(QuarterExamApp(language: LanguageController(prefs)));
}

class QuarterExamApp extends StatelessWidget {
  const QuarterExamApp({super.key, required this.language});

  final LanguageController language;

  /// Flutter's own widgets have no Turkmen; they use [materialFallbackCode].
  static Locale materialLocale(String code) =>
      Locale(kMaterialSupportedLanguages.contains(code) ? code : materialFallbackCode);

  @override
  Widget build(BuildContext context) {
    return LanguageScope(
      controller: language,
      child: ListenableBuilder(
        listenable: language,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (c) => c.t('appTitle'),
          locale: materialLocale(language.current.code),
          supportedLocales: {for (final l in appLanguages) materialLocale(l.code)}.toList(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B6E5A)),
            inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
          ),
          home: const RootGate(),
        ),
      ),
    );
  }
}
