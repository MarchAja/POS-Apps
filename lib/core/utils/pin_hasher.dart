import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Helper untuk hash PIN user dengan PBKDF2-HMAC-SHA256 + salt random.
///
/// PIN tidak pernah disimpan plain text — selalu di-derive dengan ribuan
/// iterasi agar brute-force offline mahal walau PIN pendek (4–6 digit).
/// Format hash: `pbkdf2$<iterations>$<hex>`.
/// [verify] tetap mengenali hash SHA-256 lama (legacy) demi kompatibilitas.
class PinHasher {
  PinHasher._();

  static const int _iterations = 120000;
  static const int _dkLen = 32;

  /// Generate salt random base64 (16 byte).
  static String generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Encode(bytes);
  }

  /// Hash `pin` dengan `salt` → `pbkdf2$<iterations>$<hex>`.
  static String hash(String pin, String salt, {int iterations = _iterations}) {
    final dk = _pbkdf2(utf8.encode(pin), utf8.encode(salt), iterations, _dkLen);
    return 'pbkdf2\$$iterations\$${_hex(dk)}';
  }

  /// Verifikasi `pin` terhadap `expectedHash` (PBKDF2 baru atau SHA-256 lama).
  static bool verify({
    required String pin,
    required String salt,
    required String expectedHash,
  }) {
    if (expectedHash.startsWith('pbkdf2\$')) {
      final parts = expectedHash.split('\$');
      final iter = int.tryParse(parts[1]) ?? _iterations;
      return _constEq(hash(pin, salt, iterations: iter), expectedHash);
    }
    // Legacy: SHA-256 hex dari "salt:pin".
    final legacy = sha256.convert(utf8.encode('$salt:$pin')).toString();
    return _constEq(legacy, expectedHash);
  }

  static List<int> _pbkdf2(
      List<int> pw, List<int> salt, int iterations, int dkLen) {
    final hmac = Hmac(sha256, pw);
    final out = <int>[];
    var block = 1;
    while (out.length < dkLen) {
      final idx = ByteData(4)..setUint32(0, block);
      var u = hmac.convert([...salt, ...idx.buffer.asUint8List()]).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      out.addAll(t);
      block++;
    }
    return out.sublist(0, dkLen);
  }

  static String _hex(List<int> b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

  /// Perbandingan constant-time untuk cegah timing attack.
  static bool _constEq(String a, String b) {
    if (a.length != b.length) return false;
    var r = 0;
    for (var i = 0; i < a.length; i++) {
      r |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return r == 0;
  }
}
