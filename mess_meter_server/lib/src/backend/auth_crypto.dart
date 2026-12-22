import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Salted SHA-256 PIN/password hashing + HMAC-SHA256 bearer session tokens.
/// Never stores plaintext credentials or compares hashes with non-constant-time `==`.
class AuthCrypto {
  AuthCrypto({String? secret})
      : _secret = (secret != null && secret.trim().length >= 16)
            ? secret.trim()
            : _generateSecret();

  final String _secret;
  static final Random _rng = Random.secure();

  static String _generateSecret() {
    final bytes = List<int>.generate(32, (_) => _rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String generateSalt() {
    final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String hashPin(String pin, String salt) {
    final input = utf8.encode('$salt:$pin');
    return sha256.convert(input).toString();
  }

  static bool verifyPin(String pin, String salt, String expectedHash) {
    final candidate = hashPin(pin, salt);
    return _constantTimeEquals(candidate, expectedHash);
  }

  String signToken({
    required int userId,
    required String role,
    required String rollNo,
    Duration ttl = const Duration(hours: 24),
  }) {
    final exp = DateTime.now().toUtc().add(ttl).millisecondsSinceEpoch;
    final payloadJson = jsonEncode(<String, Object>{
      'uid': userId,
      'role': role,
      'rollNo': rollNo,
      'exp': exp,
    });
    final payloadB64 = _b64Url(utf8.encode(payloadJson));
    final sig = _hmac(payloadB64);
    return '$payloadB64.$sig';
  }

  SessionClaims? verifyToken(String? token) {
    if (token == null || token.isEmpty) return null;
    final parts = token.split('.');
    if (parts.length != 2) return null;
    final payloadB64 = parts[0];
    final sig = parts[1];
    final expectedSig = _hmac(payloadB64);
    if (!_constantTimeEquals(sig, expectedSig)) return null;

    try {
      final padded = _padBase64(payloadB64);
      final decoded = jsonDecode(utf8.decode(base64Url.decode(padded)));
      if (decoded is! Map<String, dynamic>) return null;
      final exp = decoded['exp'];
      final uid = decoded['uid'];
      final role = decoded['role'];
      final rollNo = decoded['rollNo'];
      if (exp is! int || uid is! int || role is! String || rollNo is! String) {
        return null;
      }
      if (DateTime.now().toUtc().millisecondsSinceEpoch > exp) {
        return null;
      }
      return SessionClaims(userId: uid, role: role, rollNo: rollNo);
    } catch (_) {
      return null;
    }
  }

  String _hmac(String data) {
    final mac = Hmac(sha256, utf8.encode(_secret));
    final digest = mac.convert(utf8.encode(data));
    return _b64Url(Uint8List.fromList(digest.bytes));
  }

  static String _b64Url(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');

  static String _padBase64(String input) {
    final rem = input.length % 4;
    if (rem == 0) return input;
    return input + ('=' * (4 - rem));
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

class SessionClaims {
  const SessionClaims({
    required this.userId,
    required this.role,
    required this.rollNo,
  });

  final int userId;
  final String role;
  final String rollNo;
}
