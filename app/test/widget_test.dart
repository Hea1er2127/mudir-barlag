import 'package:flutter_test/flutter_test.dart';
import 'package:quarter_exam/l10n/languages.dart';

void main() {
  test('every language has every key of the reference language', () {
    for (final lang in appLanguages) {
      final missing = referenceStrings.keys.where((k) => !lang.strings.containsKey(k)).toList();
      expect(missing, isEmpty, reason: '${lang.code} is missing $missing');
    }
  });

  test('placeholders match the reference language', () {
    final placeholder = RegExp(r'\{(\w+)\}');
    Set<String> names(String s) => placeholder.allMatches(s).map((m) => m.group(1)!).toSet();
    for (final lang in appLanguages) {
      referenceStrings.forEach((key, value) {
        final text = lang.strings[key];
        if (text != null) expect(names(text), names(value), reason: '${lang.code}: $key');
      });
    }
  });

  test('default language is in the list', () {
    expect(appLanguages.map((l) => l.code), contains(defaultLanguageCode));
  });
}
