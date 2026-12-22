import 'package:flutter/foundation.dart';

import '../models.dart';

/// Thrown when the server refuses a student exam action, such as an exam that
/// has not opened yet. [code] matches an `err.<code>` translation key.
class ExamStatusException implements Exception {
  ExamStatusException(this.code);
  final String code;
  @override
  String toString() => code;
}

/// The server said no. [code] is a short reason such as `bad_login`,
/// `in_use` or `username_taken`.
/// The lowest percentage that earns each mark.
typedef MarkLimits = ({int five, int four, int three});

class BackendException implements Exception {
  BackendException(this.code);
  final String code;
  @override
  String toString() => code;
}

/// The server could not be reached.
class OfflineException implements Exception {
  @override
  String toString() => 'offline';
}

/// Everything the screens need from wherever the data lives. Today that is the
/// school exam server ([HttpBackend]); an online service can be added later by
/// writing another implementation of this class.
abstract class ExamBackend extends ChangeNotifier {
  /// Signed in user, or null.
  AppUser? get currentUser;

  /// True until the first admin account exists.
  bool get needsSetup;

  /// Where the server is, e.g. `http://192.168.1.10:8080`. Null until set.
  String? get serverUrl;
  Future<void> setServerUrl(String url);

  /// Checks the server and restores the saved sign in.
  Future<void> init();

  Future<void> setup({required String fullName, required String username, required String password});
  Future<void> signIn(String username, String password);

  /// Signs a student in with their QR card, which also says where the server is.
  Future<void> signInWithCard(String url, String token);
  Future<void> signOut();

  /// Admin only.
  Future<void> changePassword(String oldPassword, String newPassword);
  Future<MarkLimits> markLimits();
  Future<void> saveMarkLimits(MarkLimits limits);

  // admin
  Future<List<SchoolClass>> classes();
  Future<void> saveClass(String? id, int grade, String letter);
  Future<void> deleteClass(String id);
  Future<List<Student>> students(String classId);

  /// Returns the usernames that failed, with the reason.
  Future<Map<String, String>> createStudents(
      String classId, List<({String fullName, String username, String password})> list);
  Future<void> updateStudent(String id, String fullName);
  Future<void> resetPassword(String userId, String password);
  Future<void> deleteStudent(String userId);
  Future<List<Subject>> subjects();
  Future<List<Question>> questions({String? subjectId, int? grade});
  Future<void> saveQuestion(Question q);
  Future<void> deleteQuestion(String id);
  Future<List<Exam>> exams();
  Future<void> saveExam(Exam e);

  /// [flag] is `published` or `results_released`.
  Future<void> setExamFlag(String id, String flag, bool value);
  Future<void> deleteExam(String id);
  Future<ExamResults> results(String examId);

  /// QR cards of a class (or one student), and the server's network addresses.
  Future<({List<String> addresses, List<QrCard> cards})> qrCards(String classId, {String? userId});

  /// Stops the student's old card from working.
  Future<void> newQr(String userId);

  // student
  Future<List<StudentExam>> studentExams();

  /// Starts or resumes an attempt. Throws [ExamStatusException] when refused.
  Future<Map<String, dynamic>> startAttempt(String examId);

  /// Returns ok, submitted or time_over.
  Future<String> saveAnswers(String attemptId, Map<String, Object?> answers);
  Future<void> submitAttempt(String attemptId, Map<String, Object?> answers);
  Future<Map<String, dynamic>> reviewAttempt(String attemptId);
}

/// The backend the app uses. Set once in main().
late ExamBackend backend;
