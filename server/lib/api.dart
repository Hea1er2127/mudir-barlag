import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'service.dart';

typedef _Handler = Object? Function(User? me, String token, Map<String, dynamic> args);

/// JSON API: POST /api/<method> with a JSON object body.
/// Signed in calls send `Authorization: Bearer <token>`.
/// Replies `{"data": ...}` or `{"error": "<code>"}`.
class Api {
  Api(this.service);
  final ExamService service;

  late final Map<String, (String, _Handler)> _methods = {
    // anyone
    'status': ('public', (_, _, _) => {'needs_setup': service.needsSetup(), 'server_time': DateTime.now().toUtc().toIso8601String()}),
    'setup': ('public', (_, _, a) => service.setup(a)),
    'login': ('public', (_, _, a) => service.login(a)),
    'login_qr': ('public', (_, _, a) => service.loginQr(a)),
    // any signed in user
    'me': ('user', (me, _, _) => me!.toJson()),
    'logout': ('user', (_, token, _) => service.logout(token)),
    'attempt_review': ('user', (me, _, a) => service.attemptReview(me!, a)),
    // admin
    'classes': ('admin', (_, _, _) => service.classes()),
    'save_class': ('admin', (_, _, a) => service.saveClass(a)),
    'delete_class': ('admin', (_, _, a) => service.deleteClass(a)),
    'students': ('admin', (_, _, a) => service.students(a)),
    'create_students': ('admin', (_, _, a) => service.createStudents(a)),
    'update_student': ('admin', (_, _, a) => service.updateStudent(a)),
    'reset_password': ('admin', (_, _, a) => service.resetPassword(a)),
    'delete_student': ('admin', (_, _, a) => service.deleteStudent(a)),
    'qr_cards': ('admin', (_, _, a) => service.qrCards(a)),
    'new_qr': ('admin', (_, _, a) => service.newQr(a)),
    'subjects': ('admin', (_, _, _) => service.subjects()),
    'questions': ('admin', (_, _, a) => service.questions(a)),
    'save_question': ('admin', (_, _, a) => service.saveQuestion(a)),
    'delete_question': ('admin', (_, _, a) => service.deleteQuestion(a)),
    'exams': ('admin', (_, _, _) => service.exams()),
    'save_exam': ('admin', (_, _, a) => service.saveExam(a)),
    'set_exam_flag': ('admin', (_, _, a) => service.setExamFlag(a)),
    'delete_exam': ('admin', (_, _, a) => service.deleteExam(a)),
    'exam_results': ('admin', (_, _, a) => service.examResults(a)),
    'change_password': ('admin', (me, token, a) => service.changePassword(me!, token, a)),
    'mark_limits': ('admin', (_, _, _) => service.markLimits()),
    'save_mark_limits': ('admin', (_, _, a) => service.saveMarkLimits(a)),
    // student
    'student_exams': ('student', (me, _, _) => service.studentExams(me!)),
    'start_attempt': ('student', (me, _, a) => service.startAttempt(me!, a)),
    'save_answers': ('student', (me, _, a) => service.saveAnswers(me!, a)),
    'submit_attempt': ('student', (me, _, a) => service.submitAttempt(me!, a)),
  };

  static const _cors = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'authorization, content-type',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
  };

  Response _json(Object body, [int status = 200]) =>
      Response(status, body: jsonEncode(body), headers: {..._cors, 'content-type': 'application/json; charset=utf-8'});

  Future<Response> call(Request request) async {
    if (request.method == 'OPTIONS') return Response.ok('', headers: _cors);
    final name = request.url.pathSegments.length == 2 ? request.url.pathSegments[1] : '';
    final method = _methods[name];
    if (request.method != 'POST' || method == null) return _json({'error': 'not_found'}, 404);

    final auth = request.headers['authorization'] ?? '';
    final token = auth.startsWith('Bearer ') ? auth.substring(7) : '';
    final me = token.isEmpty ? null : service.userForToken(token);
    final (access, handler) = method;
    if (access != 'public' && me == null) return _json({'error': 'unauthorized'}, 401);
    if ((access == 'admin' && !me!.isAdmin) || (access == 'student' && me!.role != 'student')) {
      return _json({'error': 'forbidden'}, 403);
    }

    try {
      final text = await request.readAsString();
      final args = text.isEmpty ? <String, dynamic>{} : (jsonDecode(text) as Map).cast<String, dynamic>();
      return _json({'data': handler(me, token, args)});
    } on ApiException catch (e) {
      return _json({'error': e.code}, e.status);
    } on FormatException {
      return _json({'error': 'bad_request'}, 400);
    } on TypeError {
      return _json({'error': 'bad_request'}, 400);
    }
  }
}
