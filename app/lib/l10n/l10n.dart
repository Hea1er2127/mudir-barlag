import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'languages.dart';

export 'languages.dart';

/// Holds the chosen language and remembers it between launches.
class LanguageController extends ChangeNotifier {
  LanguageController(this._prefs) {
    final saved = _prefs.getString(_key);
    _current = _find(saved) ?? _find(defaultLanguageCode) ?? appLanguages.first;
  }

  static const _key = 'language';
  final SharedPreferences _prefs;
  late AppLanguage _current;

  AppLanguage get current => _current;

  static AppLanguage? _find(String? code) {
    for (final l in appLanguages) {
      if (l.code == code) return l;
    }
    return null;
  }

  void select(AppLanguage language) {
    if (language.code == _current.code) return;
    _current = language;
    _prefs.setString(_key, language.code);
    notifyListeners();
  }

  /// Looks up [key] in the current language, falling back to the reference
  /// language and then to the key itself. `{name}` placeholders are filled
  /// from [args].
  String tr(String key, [Map<String, Object?> args = const {}]) {
    var text = _current.strings[key] ?? referenceStrings[key] ?? key;
    args.forEach((name, value) => text = text.replaceAll('{$name}', '$value'));
    return text;
  }
}

class LanguageScope extends InheritedNotifier<LanguageController> {
  const LanguageScope({super.key, required LanguageController controller, required super.child})
      : super(notifier: controller);

  static LanguageController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()!.notifier!;
}

extension TrContext on BuildContext {
  /// Translates [key] for the current language.
  String t(String key, [Map<String, Object?> args = const {}]) =>
      LanguageScope.of(this).tr(key, args);

  String get languageCode => LanguageScope.of(this).current.code;
}
