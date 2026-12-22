import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models.dart';
import 'backend.dart';

/// Talks to the school exam server (the `server` folder) over the local network.
class HttpBackend extends ExamBackend {
  HttpBackend(this._prefs, {http.Client? client}) : _client = client ?? http.Client() {
    _serverUrl = _prefs.getString(_urlKey);
    // The web admin panel is served by the exam server itself.
    if (_serverUrl == null && kIsWeb && Uri.base.scheme.startsWith('http')) _serverUrl = Uri.base.origin;
    _token = _prefs.getString(_tokenKey);
  }

  static const _urlKey = 'server_url';
  static const _tokenKey = 'session_token';

  final SharedPreferences _prefs;
  final http.Client _client;
  String? _serverUrl;
  String? _token;
  AppUser? _user;
  bool _needsSetup = false;

  @override
  AppUser? get currentUser => _user;
  @override
  bool get needsSetup => _needsSetup;
  @override
  String? get serverUrl => _serverUrl;

  /// "192.168.1.10" becomes "http://192.168.1.10:8080".
  static String normalizeUrl(String input) {
    var s = input.trim();
    if (!s.contains('://')) s = 'http://$s';
    var uri = Uri.parse(s);
    if (!uri.hasPort) uri = uri.replace(port: defaultServerPort);
    return uri.origin;
  }

  @override
  Future<void> setServerUrl(String url) async {
    _serverUrl = normalizeUrl(url);
    await _prefs.setString(_urlKey, _serverUrl!);
    await init();
  }

  @override
  Future<void> init() async {
    if (_serverUrl == null) return;
    final status = await _call('status') as Map;
    _needsSetup = status['needs_setup'] == true;
    if (_token != null && _user == null) {
      try {
        _user = AppUser.fromJson((await _call('me') as Map).cast<String, dynamic>());
      } on BackendException {
        await _setToken(null);
      }
    }
    notifyListeners();
  }

  Future<void> _setToken(String? token) async {
    _token = token;
    token == null ? await _prefs.remove(_tokenKey) : await _prefs.setString(_tokenKey, token);
  }

  Future<Object?> _call(String method, [Map<String, Object?> args = const {}]) async {
    if (_serverUrl == null) throw OfflineException();
    final http.Response res;
    try {
      res = await _client
          .post(Uri.parse('$_serverUrl/api/$method'),
              headers: {
                'content-type': 'application/json',
                if (_token != null) 'authorization': 'Bearer $_token',
              },
              body: jsonEncode(args))
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw OfflineException();
    }
    final Map body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes)) as Map;
    } catch (_) {
      throw BackendException('bad_response');
    }
    if (body['error'] != null) {
      final code = '${body['error']}';
      if (code == 'unauthorized' && _user != null) {
        // Signed out elsewhere, for example after a password reset.
        _user = null;
        await _setToken(null);
        notifyListeners();
      }
      throw BackendException(code);
    }
    return body['data'];
  }

  List<Map<String, dynamic>> _list(Object? data) => (data as List).cast<Map<String, dynamic>>();

  // ---------------------------------------------------------------- auth

  Future<void> _signedIn(Object? data) async {
    final m = (data as Map).cast<String, dynamic>();
    await _setToken(m['token'] as String);
    _user = AppUser.fromJson((m['user'] as Map).cast<String, dynamic>());
    _needsSetup = false;
    notifyListeners();
  }

  @override
  Future<void> setup({required String fullName, required String username, required String password}) async =>
      _signedIn(await _call('setup', {'full_name': fullName, 'username': username, 'password': password}));

  @override
  Future<void> signIn(String username, String password) async =>
      _signedIn(await _call('login', {'username': username.trim().toLowerCase(), 'password': password}));

  @override
  Future<void> signInWithCard(String url, String token) async {
    final previous = _serverUrl;
    try {
      await setServerUrl(url);
    } on OfflineException {
      // The computer's address may have changed since the card was printed.
      if (previous == null || previous == normalizeUrl(url)) rethrow;
      await setServerUrl(previous);
    }
    await _signedIn(await _call('login_qr', {'token': token}));
  }

  @override
  Future<void> signOut() async {
    try {
      await _call('logout');
    } catch (_) {
      // Signing out on this device still works without the server.
    }
    _user = null;
    await _setToken(null);
    notifyListeners();
  }

  // ---------------------------------------------------------------- admin

  @override
  Future<void> changePassword(String oldPassword, String newPassword) async =>
      await _call('change_password', {'old_password': oldPassword, 'new_password': newPassword});

  @override
  Future<MarkLimits> markLimits() async {
    final j = await _call('mark_limits') as Map;
    return (five: j['five'] as int, four: j['four'] as int, three: j['three'] as int);
  }

  @override
  Future<void> saveMarkLimits(MarkLimits limits) async =>
      await _call('save_mark_limits', {'five': limits.five, 'four': limits.four, 'three': limits.three});

  @override
  Future<List<SchoolClass>> classes() async => _list(await _call('classes')).map(SchoolClass.fromJson).toList();

  @override
  Future<void> saveClass(String? id, int grade, String letter) =>
      _call('save_class', {'id': id, 'grade': grade, 'letter': letter});

  @override
  Future<void> deleteClass(String id) => _call('delete_class', {'id': id});

  @override
  Future<List<Student>> students(String classId) async =>
      _list(await _call('students', {'class_id': classId})).map(Student.fromJson).toList();

  @override
  Future<Map<String, String>> createStudents(
      String classId, List<({String fullName, String username, String password})> list) async {
    final res = await _call('create_students', {
      'class_id': classId,
      'students': [
        for (final s in list) {'full_name': s.fullName, 'username': s.username, 'password': s.password}
      ],
    }) as Map;
    return {
      for (final r in res['results'] as List)
        if (r['error'] != null) '${r['username']}': '${r['error']}'
    };
  }

  @override
  Future<void> updateStudent(String id, String fullName) =>
      _call('update_student', {'id': id, 'full_name': fullName});

  @override
  Future<void> resetPassword(String userId, String password) =>
      _call('reset_password', {'id': userId, 'password': password});

  @override
  Future<void> deleteStudent(String userId) => _call('delete_student', {'id': userId});

  @override
  Future<List<Subject>> subjects() async => _list(await _call('subjects')).map(Subject.fromJson).toList();

  @override
  Future<List<Question>> questions({String? subjectId, int? grade}) async =>
      _list(await _call('questions', {'subject_id': subjectId, 'grade': grade})).map(Question.fromJson).toList();

  @override
  Future<void> saveQuestion(Question q) => _call('save_question', {'id': q.id, 'question': q.toJson()});

  @override
  Future<void> deleteQuestion(String id) => _call('delete_question', {'id': id});

  @override
  Future<List<Exam>> exams() async => _list(await _call('exams')).map(Exam.fromJson).toList();

  @override
  Future<void> saveExam(Exam e) => _call('save_exam', {
        'exam': {...e.toRow(), 'id': e.id, 'class_ids': e.classIds, 'question_ids': e.questionIds},
      });

  @override
  Future<void> setExamFlag(String id, String flag, bool value) =>
      _call('set_exam_flag', {'id': id, 'flag': flag, 'value': value});

  @override
  Future<void> deleteExam(String id) => _call('delete_exam', {'id': id});

  @override
  Future<ExamResults> results(String examId) async =>
      ExamResults.fromJson((await _call('exam_results', {'exam_id': examId}) as Map).cast<String, dynamic>());

  @override
  Future<({List<String> addresses, List<QrCard> cards})> qrCards(String classId, {String? userId}) async {
    final res = await _call('qr_cards', {'class_id': classId, 'user_id': userId}) as Map;
    return (
      addresses: (res['addresses'] as List).cast<String>(),
      cards: _list(res['cards']).map(QrCard.fromJson).toList(),
    );
  }

  @override
  Future<void> newQr(String userId) => _call('new_qr', {'id': userId});

  // ---------------------------------------------------------------- student

  @override
  Future<List<StudentExam>> studentExams() async =>
      _list(await _call('student_exams')).map(StudentExam.fromJson).toList();

  @override
  Future<Map<String, dynamic>> startAttempt(String examId) async {
    final res = (await _call('start_attempt', {'exam_id': examId}) as Map).cast<String, dynamic>();
    if (res['status'] != 'ok') throw ExamStatusException(res['status'] as String);
    return res;
  }

  @override
  Future<String> saveAnswers(String attemptId, Map<String, Object?> answers) async =>
      (await _call('save_answers', {'attempt_id': attemptId, 'answers': answers}) as Map)['status'] as String;

  @override
  Future<void> submitAttempt(String attemptId, Map<String, Object?> answers) =>
      _call('submit_attempt', {'attempt_id': attemptId, 'answers': answers});

  @override
  Future<Map<String, dynamic>> reviewAttempt(String attemptId) async {
    final res = (await _call('attempt_review', {'attempt_id': attemptId}) as Map).cast<String, dynamic>();
    if (res['status'] != 'ok') throw ExamStatusException(res['status'] as String);
    return res;
  }
}
