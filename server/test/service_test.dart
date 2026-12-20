import 'dart:convert';
import 'dart:io';

import 'package:mudir_barlag_server/api.dart';
import 'package:mudir_barlag_server/db.dart';
import 'package:mudir_barlag_server/service.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  late ExamService s;
  late Api api;
  var now = DateTime.utc(2026, 12, 20, 9);
  late String adminToken, amanToken, mayaToken, class9a, class9b, math, examId;
  late List<String> qIds;

  Future<(int, Object?)> call(String method, [Map<String, Object?> args = const {}, String? token]) async {
    final res = await api.call(Request('POST', Uri.parse('http://x/api/$method'),
        body: jsonEncode(args), headers: {if (token != null) 'authorization': 'Bearer $token'}));
    final body = jsonDecode(await res.readAsString()) as Map;
    return (res.statusCode, body['data'] ?? body['error']);
  }

  Future<Object?> ok(String method, [Map<String, Object?> args = const {}, String? token]) async {
    final (code, data) = await call(method, args, token);
    expect(code, 200, reason: '$method -> $data');
    return data;
  }

  setUp(() async {
    now = DateTime.utc(2026, 12, 20, 9);
    s = ExamService(openExamDatabase(':memory:'), clock: () => now);
    api = Api(s);

    expect((await ok('status') as Map)['needs_setup'], true);
    adminToken = (await ok('setup', {'full_name': 'Admin', 'username': 'admin', 'password': 'secret1'}) as Map)['token'];
    await ok('save_class', {'name': '9A'}, adminToken);
    await ok('save_class', {'name': '9B'}, adminToken);
    final classes = (await ok('classes', {}, adminToken) as List).cast<Map>();
    class9a = classes.firstWhere((c) => c['name'] == '9A')['id'];
    class9b = classes.firstWhere((c) => c['name'] == '9B')['id'];
    await ok('create_students', {'class_id': class9a, 'students': [{'full_name': 'Aman', 'username': 'Aman', 'password': 'secret1'}]}, adminToken);
    await ok('create_students', {'class_id': class9b, 'students': [{'full_name': 'Maya', 'username': 'maya', 'password': 'secret1'}]}, adminToken);
    amanToken = (await ok('login', {'username': 'aman', 'password': 'secret1'}) as Map)['token'];
    mayaToken = (await ok('login', {'username': 'maya', 'password': 'secret1'}) as Map)['token'];

    await ok('save_subject', {'name': 'Math'}, adminToken);
    math = ((await ok('subjects', {}, adminToken) as List).first as Map)['id'];
    for (final q in [
      {'type': 'single', 'body': '2+2?', 'options': ['3', '4', '5'], 'correct': 1, 'points': 2},
      {'type': 'true_false', 'body': 'Sky is blue', 'options': [], 'correct': true, 'points': 1},
      {'type': 'short', 'body': 'Capital', 'options': [], 'correct': ['Aşgabat', 'Ashgabat'], 'points': 1},
    ]) {
      await ok('save_question', {'question': {...q, 'subject_id': math, 'topic': ''}}, adminToken);
    }
    final qs = (await ok('questions', {}, adminToken) as List).cast<Map>();
    String id(String body) => qs.firstWhere((q) => q['body'] == body)['id'];
    qIds = [id('2+2?'), id('Sky is blue'), id('Capital')];
    examId = (await ok('save_exam', {
      'exam': {
        'title': 'Q2 Math', 'subject_id': math,
        'starts_at': now.subtract(const Duration(hours: 1)).toIso8601String(),
        'ends_at': now.add(const Duration(hours: 1)).toIso8601String(),
        'duration_minutes': 40, 'published': true, 'class_ids': [class9a], 'question_ids': qIds,
      }
    }, adminToken) as Map)['id'];
  });

  test('setup only works once', () async {
    final (code, err) = await call('setup', {'username': 'evil', 'password': 'secret1'});
    expect(code, 403);
    expect(err, 'already_set_up');
  });

  test('wrong password and wrong roles are refused', () async {
    expect((await call('login', {'username': 'aman', 'password': 'nope'})).$1, 401);
    expect((await call('questions', {}, amanToken)).$1, 403);
    expect((await call('exams', {}, amanToken)).$1, 403);
    expect((await call('student_exams', {}, adminToken)).$1, 403);
    expect((await call('classes')).$1, 401);
  });

  test('duplicate username is reported per student', () async {
    final r = await ok('create_students', {'class_id': class9a, 'students': [
      {'full_name': 'X', 'username': 'aman', 'password': 'secret1'},
      {'full_name': 'Y', 'username': 'a', 'password': 'secret1'},
      {'full_name': 'Z', 'username': 'zoe', 'password': '123'},
    ]}, adminToken) as Map;
    expect((r['results'] as List).map((e) => e['error']), ['username_taken', 'bad_username', 'short_password']);
  });

  test('full exam: shuffle, no answer key, save, resume, submit, release', () async {
    final exams = (await ok('student_exams', {}, amanToken) as List).cast<Map>();
    expect(exams.single['status'], 'available');
    expect((await ok('student_exams', {}, mayaToken) as List), isEmpty);
    expect((await ok('start_attempt', {'exam_id': examId}, mayaToken) as Map)['status'], 'not_allowed');

    final start = await ok('start_attempt', {'exam_id': examId}, amanToken) as Map;
    expect(start['status'], 'ok');
    expect(jsonEncode(start), isNot(contains('correct')));
    expect(DateTime.parse(start['deadline']), now.add(const Duration(minutes: 40)));
    final attemptId = start['attempt_id'];

    await ok('save_answers', {'attempt_id': attemptId, 'answers': {qIds[0]: 1, qIds[1]: false, qIds[2]: '  ASHGABAT '}}, amanToken);
    // Maya cannot write into Aman's attempt.
    expect((await ok('save_answers', {'attempt_id': attemptId, 'answers': {}}, mayaToken) as Map)['status'], 'not_found');

    final resumed = await ok('start_attempt', {'exam_id': examId}, amanToken) as Map;
    expect(resumed['attempt_id'], attemptId);
    final answers = {for (final q in resumed['questions'] as List) q['id']: q['answer']};
    expect(answers, {qIds[0]: 1, qIds[1]: false, qIds[2]: '  ASHGABAT '});

    await ok('submit_attempt', {'attempt_id': attemptId, 'answers': {}}, amanToken);
    final after = (await ok('student_exams', {}, amanToken) as List).single as Map;
    expect(after['status'], 'finished');
    expect(after['score'], isNull, reason: 'hidden until released');
    expect((await ok('attempt_review', {'attempt_id': attemptId}, amanToken) as Map)['status'], 'not_released');
    expect((await ok('start_attempt', {'exam_id': examId}, amanToken) as Map)['status'], 'already_submitted');

    final results = (await ok('exam_results', {'exam_id': examId}, adminToken) as List).single as Map;
    expect([results['status'], results['score'], results['max_score']], ['finished', 3, 4]);

    await ok('set_exam_flag', {'id': examId, 'flag': 'results_released', 'value': true}, adminToken);
    final review = await ok('attempt_review', {'attempt_id': attemptId}, amanToken) as Map;
    expect(review['score'], 3);
    expect((review['questions'] as List).map((q) => q['is_correct']).toList()..sort((a, b) => a ? 1 : -1),
        [false, true, true]);
  });

  test('time runs out: late saves refused, attempt graded automatically', () async {
    final start = await ok('start_attempt', {'exam_id': examId}, amanToken) as Map;
    await ok('save_answers', {'attempt_id': start['attempt_id'], 'answers': {qIds[1]: true}}, amanToken);
    now = now.add(const Duration(minutes: 41));
    expect((await ok('save_answers', {'attempt_id': start['attempt_id'], 'answers': {qIds[0]: 1}}, amanToken) as Map)['status'],
        'time_over');
    final r = (await ok('exam_results', {'exam_id': examId}, adminToken) as List).single as Map;
    expect([r['status'], r['score']], ['finished', 1]);
  });

  test('exam window: not open yet, then closed', () async {
    now = now.subtract(const Duration(hours: 2));
    expect((await ok('start_attempt', {'exam_id': examId}, amanToken) as Map)['status'], 'not_started');
    now = now.add(const Duration(hours: 4));
    expect((await ok('start_attempt', {'exam_id': examId}, amanToken) as Map)['status'], 'closed');
    expect(((await ok('student_exams', {}, amanToken) as List).single as Map)['status'], 'missed');
  });

  test('cannot delete things that are in use', () async {
    expect(await call('delete_question', {'id': qIds[0]}, adminToken), (400, 'in_use'));
    expect(await call('delete_subject', {'id': math}, adminToken), (400, 'in_use'));
  });

  test('deadline is capped by the exam closing time', () async {
    now = now.add(const Duration(minutes: 50)); // 10 minutes before closing
    final start = await ok('start_attempt', {'exam_id': examId}, amanToken) as Map;
    expect(DateTime.parse(start['deadline']), DateTime.utc(2026, 12, 20, 10));
  });

  test('database survives a restart', () async {
    final dir = Directory.systemTemp.createTempSync();
    final path = '${dir.path}/exams.db';
    final s1 = ExamService(openExamDatabase(path));
    s1.setup({'full_name': 'A', 'username': 'admin', 'password': 'secret1'});
    s1.db.dispose();
    final s2 = ExamService(openExamDatabase(path));
    expect(s2.needsSetup(), false);
    expect(s2.login({'username': 'admin', 'password': 'secret1'})['token'], isNotNull);
    s2.db.dispose();
    dir.deleteSync(recursive: true);
  });
}
