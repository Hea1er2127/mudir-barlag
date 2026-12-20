import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Keeps a student's answers on the phone until the server has them, so a
/// dropped connection or a closed app loses nothing.
class AnswerStore {
  AnswerStore(this._prefs, this.attemptId);

  final SharedPreferences _prefs;
  final String attemptId;

  String get _key => 'pending_answers_$attemptId';

  /// Answers not yet confirmed by the server.
  Map<String, Object?> pending() {
    final raw = _prefs.getString(_key);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).cast<String, Object?>();
  }

  Future<void> put(String questionId, Object? answer) {
    final p = pending()..[questionId] = answer;
    return _prefs.setString(_key, jsonEncode(p));
  }

  /// Drops the given answers if they have not changed since they were sent.
  Future<void> confirm(Map<String, Object?> sent) {
    final p = pending();
    sent.forEach((k, v) {
      if (jsonEncode(p[k]) == jsonEncode(v)) p.remove(k);
    });
    return p.isEmpty ? _prefs.remove(_key) : _prefs.setString(_key, jsonEncode(p));
  }

  Future<void> clear() => _prefs.remove(_key);
}
