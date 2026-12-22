import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quarter_exam/l10n/l10n.dart';
import 'package:quarter_exam/main.dart';
import 'package:quarter_exam/services/backend.dart';
import 'package:quarter_exam/services/http_backend.dart';
import 'package:quarter_exam/widgets/background.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('phone: QR first, password second after the server address', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    backend = HttpBackend(prefs,
        client: MockClient((r) async => http.Response(jsonEncode({'data': {'needs_setup': false}}), 200)));
    final language = LanguageController(prefs);
    await tester.pumpWidget(MudirBarlagApp(language: language, background: BackgroundController(prefs)));
    await tester.pumpAndSettle();
    final t = language.current.strings;

    expect(find.text(t['scanQr']!), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(find.text(t['passwordSignIn']!));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '192.168.1.10');
    await tester.tap(find.text(t['connect']!));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text(t['scanQr']!), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
