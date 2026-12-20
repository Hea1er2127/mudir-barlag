import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

final _random = Random.secure();

String randomToken([int bytes = 24]) =>
    base64Url.encode(List<int>.generate(bytes, (_) => _random.nextInt(256))).replaceAll('=', '');

/// Random id for new rows.
String newId() => randomToken(12);

const _iterations = 20000;

/// PBKDF2-HMAC-SHA256. Stored as "pbkdf2$iterations$salt$hash".
String hashPassword(String password) {
  final salt = randomToken(16);
  return 'pbkdf2\$$_iterations\$$salt\$${_pbkdf2(password, salt, _iterations)}';
}

bool verifyPassword(String password, String stored) {
  final parts = stored.split('\$');
  if (parts.length != 4 || parts[0] != 'pbkdf2') return false;
  final expected = parts[3];
  final actual = _pbkdf2(password, parts[2], int.parse(parts[1]));
  // Constant-time compare.
  if (actual.length != expected.length) return false;
  var diff = 0;
  for (var i = 0; i < actual.length; i++) {
    diff |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
  }
  return diff == 0;
}

String _pbkdf2(String password, String salt, int iterations) {
  final hmac = Hmac(sha256, utf8.encode(password));
  final block = Uint8List.fromList([...utf8.encode(salt), 0, 0, 0, 1]);
  var u = hmac.convert(block).bytes;
  final out = List<int>.from(u);
  for (var i = 1; i < iterations; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < out.length; j++) {
      out[j] ^= u[j];
    }
  }
  return base64.encode(out);
}
