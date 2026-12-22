import 'dart:convert';
import 'dart:io';

import 'package:mudir_barlag_server/api.dart';
import 'package:mudir_barlag_server/db.dart';
import 'package:mudir_barlag_server/service.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';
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
    s = ExamService(openExamDatabase(':memory:', seedQuestions: false), clock: () => now);
    api = Api(s);

    expect((await ok('status') as Map)['needs_setup'], true);
    adminToken = (await ok('setup', {'full_name': 'Admin', 'username': 'admin', 'password': 'secret1'}) as Map)['token'];
    await ok('save_class', {'grade': 9, 'letter': 'A'}, adminToken);
    await ok('save_class', {'grade': 9, 'letter': 'B'}, adminToken);
    final classes = (await ok('classes', {}, adminToken) as List).cast<Map>();
    class9a = classes.firstWhere((c) => c['name'] == '9A')['id'];
    class9b = classes.firstWhere((c) => c['name'] == '9B')['id'];
    await ok('create_students', {'class_id': class9a, 'students': [{'full_name': 'Aman', 'username': 'Aman', 'password': 'secret1'}]}, adminToken);
    await ok('create_students', {'class_id': class9b, 'students': [{'full_name': 'Maya', 'username': 'maya', 'password': 'secret1'}]}, adminToken);
    amanToken = (await ok('login', {'username': 'aman', 'password': 'secret1'}) as Map)['token'];
    mayaToken = (await ok('login', {'username': 'maya', 'password': 'secret1'}) as Map)['token'];

    final subjects = (await ok('subjects', {}, adminToken) as List).cast<Map>();
    math = subjects.firstWhere((x) => x['code'] == 'math')['id'];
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
        'title': 'Q2 Math',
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

    final results = (await ok('exam_results', {'exam_id': examId}, adminToken) as Map)['rows'].single as Map;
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
    final r = (await ok('exam_results', {'exam_id': examId}, adminToken) as Map)['rows'].single as Map;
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
  });

  test('deadline is capped by the exam closing time', () async {
    now = now.add(const Duration(minutes: 50)); // 10 minutes before closing
    final start = await ok('start_attempt', {'exam_id': examId}, amanToken) as Map;
    expect(DateTime.parse(start['deadline']), DateTime.utc(2026, 12, 20, 10));
  });

  test('subjects are built in', () async {
    final subjects = (await ok('subjects', {}, adminToken) as List).cast<Map>();
    expect(subjects, hasLength(15));
    expect((await call('save_subject', {'name': 'X'}, adminToken)).$1, 404);
  });

  test('classes are picked from grades 3-12 and letters A-L, once each', () async {
    expect(await call('save_class', {'grade': 9, 'letter': 'A'}, adminToken), (400, 'duplicate'));
    expect(await call('save_class', {'grade': 2, 'letter': 'A'}, adminToken), (400, 'bad_class'));
    expect(await call('save_class', {'grade': 9, 'letter': 'M'}, adminToken), (400, 'bad_class'));
    await ok('save_class', {'grade': 5, 'letter': 'Ç'}, adminToken);
  });

  test('one exam cannot mix grades', () async {
    await ok('save_class', {'grade': 10, 'letter': 'A'}, adminToken);
    final ten = (await ok('classes', {}, adminToken) as List).firstWhere((c) => c['name'] == '10A')['id'];
    final (_, err) = await call('save_exam', {'exam': {
      'title': 'X', 'starts_at': now.toIso8601String(), 'ends_at': now.add(const Duration(hours: 1)).toIso8601String(),
      'duration_minutes': 10, 'class_ids': [class9a, ten], 'question_ids': qIds,
    }}, adminToken);
    expect(err, 'mixed_grades');
  });

  test('several subjects: grouped questions and a score per subject', () async {
    final subjects = (await ok('subjects', {}, adminToken) as List).cast<Map>();
    final physics = subjects.firstWhere((x) => x['code'] == 'physics')['id'];
    await ok('save_question', {'question': {'type': 'true_false', 'body': 'F = ma', 'correct': true, 'points': 3,
      'grade': 9, 'subject_id': physics}}, adminToken);
    final fq = (await ok('questions', {'subject_id': physics, 'grade': 9}, adminToken) as List).single['id'];
    expect(await ok('questions', {'subject_id': physics, 'grade': 8}, adminToken), isEmpty);
    final id = (await ok('save_exam', {'exam': {
      'title': 'Two', 'starts_at': now.toIso8601String(), 'ends_at': now.add(const Duration(hours: 1)).toIso8601String(),
      'duration_minutes': 30, 'published': true, 'class_ids': [class9a], 'question_ids': [qIds[0], fq, qIds[1], qIds[2]],
    }}, adminToken) as Map)['id'];

    final start = await ok('start_attempt', {'exam_id': id}, amanToken) as Map;
    final codes = [for (final q in start['questions']) q['subject_code']];
    expect(codes, ['math', 'math', 'math', 'physics']);
    await ok('submit_attempt', {'attempt_id': start['attempt_id'], 'answers': {qIds[0]: 1, qIds[1]: true, fq: true}},
        amanToken);

    final res = await ok('exam_results', {'exam_id': id}, adminToken) as Map;
    expect([for (final x in res['subjects']) x['code']], ['math', 'physics']);
    final row = res['rows'].single as Map;
    expect([row['score'], row['max_score'], row['mark']], [6, 7, 5]);
    expect(row['subject_scores'], {math: [3, 4, 4], physics: [3, 3, 5]});
  });

  test('QR card signs a student in until it is replaced', () async {
    s.addresses = ['http://192.168.1.10:8080'];
    final res = await ok('qr_cards', {'class_id': class9a}, adminToken) as Map;
    expect(res['addresses'], ['http://192.168.1.10:8080']);
    final card = (res['cards'] as List).single as Map;
    expect((await ok('qr_cards', {'class_id': class9a}, adminToken) as Map)['cards'].single['token'], card['token']);

    final session = await ok('login_qr', {'token': card['token']}) as Map;
    expect(session['user']['username'], 'aman');
    expect((await call('login_qr', {'token': 'wrong'})).$1, 401);
    expect((await call('login_qr', {})).$1, 401);
    expect((await call('qr_cards', {'class_id': class9a}, amanToken)).$1, 403);

    await ok('new_qr', {'id': session['user']['id']}, adminToken);
    expect(await call('login_qr', {'token': card['token']}), (401, 'bad_qr'));
    expect((await call('student_exams', {}, session['token'])).$1, 401);
  });

  test('upgrading a first-version database keeps data and adds the question bank', () {
    final dir = Directory.systemTemp.createTempSync();
    final path = '${dir.path}/exams.db';
    final old = sqlite3.open(path);
    old.execute(schemaV1ForTest);
    old.execute("INSERT INTO classes (id, name, created_at) VALUES ('c1', '9A', 0), ('c2', 'Old class', 0)");
    old.execute("INSERT INTO subjects (id, name, created_at) VALUES ('m', 'Matematika', 0)");
    old.execute('PRAGMA user_version = 1');
    old.close();

    final db = openExamDatabase(path);
    expect(db.select("SELECT grade, letter FROM classes WHERE id = 'c1'").first.values, [9, 'A']);
    expect(db.select("SELECT code FROM subjects WHERE id = 'm'").first['code'], 'math');
    expect(db.select('SELECT count(*) AS n FROM subjects').first['n'], 15);
    expect(db.select('SELECT count(*) AS n FROM questions').first['n'], 1030);
    db.close();
    final again = openExamDatabase(path);
    expect(again.select('SELECT count(*) AS n FROM questions').first['n'], 1030);
    again.close();
    dir.deleteSync(recursive: true);
  });

  test('a picked option is final, a written answer can be edited', () async {
    final st = await ok('start_attempt', {'exam_id': examId}, amanToken) as Map;
    final attempt = st['attempt_id'];
    await ok('save_answers', {'attempt_id': attempt, 'answers': {qIds[0]: 0, qIds[1]: false, qIds[2]: 'Mary'}}, amanToken);
    await ok('submit_attempt', {'attempt_id': attempt, 'answers': {qIds[0]: 1, qIds[1]: true, qIds[2]: 'Aşgabat'}},
        amanToken);
    final review = await ok('attempt_review', {'attempt_id': attempt}, adminToken) as Map;
    final given = {for (final q in review['questions'] as List) q['body']: q['answer']};
    expect(given, {'2+2?': 0, 'Sky is blue': false, 'Capital': 'Aşgabat'});
  });

  test('admin sees any finished answers, students only their own released ones', () async {
    final st = await ok('start_attempt', {'exam_id': examId}, amanToken) as Map;
    await ok('submit_attempt', {'attempt_id': st['attempt_id'], 'answers': {qIds[0]: 1}}, amanToken);
    final args = {'attempt_id': st['attempt_id']};
    expect((await ok('attempt_review', args, adminToken) as Map)['status'], 'ok');
    expect((await ok('attempt_review', args, amanToken) as Map)['status'], 'not_released');
    expect((await ok('attempt_review', args, mayaToken) as Map)['status'], 'not_found');
    final rows = (await ok('exam_results', {'exam_id': examId}, adminToken) as Map)['rows'] as List;
    expect(rows.single['attempt_id'], st['attempt_id']);
  });

  test('mark limits: admin only, validated, and applied to results', () async {
    expect(await ok('mark_limits', {}, adminToken), {'five': 85, 'four': 70, 'three': 50});
    final st = await ok('start_attempt', {'exam_id': examId}, amanToken) as Map;
    await ok('submit_attempt', {'attempt_id': st['attempt_id'], 'answers': {qIds[0]: 1}}, amanToken); // 2 of 4
    Future<Object?> mark() async =>
        ((await ok('exam_results', {'exam_id': examId}, adminToken) as Map)['rows'] as List).single['mark'];
    expect(await mark(), 3);
    await ok('save_mark_limits', {'five': 50, 'four': 40, 'three': 30}, adminToken);
    expect(await mark(), 5);
    for (final bad in [{'five': 50, 'four': 60, 'three': 30}, {'five': 101, 'four': 70, 'three': 50}]) {
      expect((await call('save_mark_limits', bad, adminToken)).$2, 'bad_limits');
    }
    expect((await call('mark_limits', {}, amanToken)).$1, 403);
  });

  test('admin changes their password; students cannot use this', () async {
    final other = (await ok('login', {'username': 'admin', 'password': 'secret1'}) as Map)['token'] as String;
    expect((await call('change_password', {'old_password': 'x', 'new_password': 'secret2'}, adminToken)).$2,
        'wrong_password');
    expect((await call('change_password', {'old_password': 'secret1', 'new_password': '1'}, adminToken)).$2,
        'weak_password');
    await ok('change_password', {'old_password': 'secret1', 'new_password': 'secret2'}, adminToken);
    expect((await call('me', {}, other)).$1, 401);
    await ok('me', {}, adminToken);
    await ok('login', {'username': 'admin', 'password': 'secret2'});
    expect((await call('change_password', {'old_password': 'secret1', 'new_password': 'secret9'}, amanToken)).$1, 403);
  });

  test('database survives a restart', () async {
    final dir = Directory.systemTemp.createTempSync();
    final path = '${dir.path}/exams.db';
    final s1 = ExamService(openExamDatabase(path));
    s1.setup({'full_name': 'A', 'username': 'admin', 'password': 'secret1'});
    s1.db.close();
    final s2 = ExamService(openExamDatabase(path));
    expect(s2.needsSetup(), false);
    expect(s2.login({'username': 'admin', 'password': 'secret1'})['token'], isNotNull);
    s2.db.close();
    dir.deleteSync(recursive: true);
  });
}
