import 'en.dart';
import 'ru.dart';
import 'tk.dart';

/// One language the app can show.
class AppLanguage {
  const AppLanguage({
    required this.code,
    required this.nativeName,
    required this.strings,
  });

  /// ISO 639-1 code, also used for dates and Material widgets when Flutter
  /// supports it.
  final String code;

  /// The name shown in the language menu, written in that language.
  final String nativeName;

  final Map<String, String> strings;
}

/// The languages in the app, in menu order.
///
/// To add a language: copy en.dart to a new file, translate the values, import
/// it above and add one line here. To remove one (for example English when it
/// is no longer needed), delete its line here.
const List<AppLanguage> appLanguages = [
  AppLanguage(code: 'tk', nativeName: 'Türkmençe', strings: tk),
  AppLanguage(code: 'ru', nativeName: 'Русский', strings: ru),
  AppLanguage(code: 'en', nativeName: 'English', strings: en),
];

/// Shown on first launch, before the user picks one.
const String defaultLanguageCode = 'tk';

/// Every language must have all keys of this one (checked by a test).
const Map<String, String> referenceStrings = en;

/// Flutter has no Turkmen translations for its built-in widgets (date picker,
/// copy and paste menu). Those widgets use this language instead.
const String materialFallbackCode = 'ru';
