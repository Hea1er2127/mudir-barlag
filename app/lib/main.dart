import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/l10n.dart';
import 'screens/root_gate.dart';
import 'services/backend.dart';
import 'services/http_backend.dart';
import 'widgets/background.dart';

late final SharedPreferences prefs;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  // The school exam server on the local network. To use another kind of
  // backend later, set a different ExamBackend here.
  backend = HttpBackend(prefs);
  runApp(MudirBarlagApp(language: LanguageController(prefs), background: BackgroundController(prefs)));
}

class MudirBarlagApp extends StatelessWidget {
  const MudirBarlagApp({super.key, required this.language, required this.background});

  final LanguageController language;
  final BackgroundController background;

  /// Flutter's own widgets have no Turkmen; they use [materialFallbackCode].
  static Locale materialLocale(String code) =>
      Locale(kMaterialSupportedLanguages.contains(code) ? code : materialFallbackCode);

  @override
  Widget build(BuildContext context) {
    return BackgroundScope(
      controller: background,
      child: LanguageScope(
      controller: language,
      child: ListenableBuilder(
        listenable: Listenable.merge([language, background]),
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (c) => c.t('appTitle'),
          locale: materialLocale(language.current.code),
          supportedLocales: {for (final l in appLanguages) materialLocale(l.code)}.toList(),
          // Includes the iOS-style (Cupertino) strings too.
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: background.theme(),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            // On top of the size chosen in the phone's own settings.
            final scale = media.textScaler.scale(1) * background.textSize.scale;
            return MediaQuery(data: media.copyWith(textScaler: TextScaler.linear(scale)), child: child!);
          },
          home: const RootGate(),
        ),
      ),
      ),
    );
  }
}
