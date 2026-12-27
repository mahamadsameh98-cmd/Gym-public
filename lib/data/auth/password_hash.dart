import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// How a password is kept on the device: a salted, stretched hash, never the
/// password itself.
///
/// This is a local stand-in for a server, not a design. A real backend verifies
/// the password on the server and the device holds nothing; until then the
/// device has to be able to check a password, and a hash it can only check is
/// the least it can hold. The salt and the hash are not secrets that open
/// anything on their own.
class PasswordHash {
  const PasswordHash({required this.salt, required this.hash});

  /// Base64 salt, unique per account.
  final String salt;

  /// Base64 PBKDF2-HMAC-SHA256 over the password and the salt.
  final String hash;

  /// Rounds. High enough to make a stolen file expensive to attack, low enough
  /// that a phone signs in without a visible pause.
  static const int rounds = 60000;

  static final Random _random = Random.secure();

  static String newSalt() {
    final Uint8List bytes = Uint8List(16);
    for (int i = 0; i < bytes.length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    return base64Encode(bytes);
  }

  /// Hashes [password] with [salt]. PBKDF2-HMAC-SHA256, written out here so the
  /// parameters are visible rather than hidden behind a library default.
  static String derive(String password, String salt) {
    final Uint8List key = utf8.encode(password);
    final Uint8List saltBytes = utf8.encode(salt);
    final Hmac hmac = Hmac(sha256, key);
    final List<int> out = <int>[];
    int block = 1;
    while (out.length < 32) {
      final List<int> first = <int>[
        ...saltBytes,
        (block >> 24) & 0xff,
        (block >> 16) & 0xff,
        (block >> 8) & 0xff,
        block & 0xff,
      ];
      List<int> u = hmac.convert(first).bytes;
      final List<int> acc = List<int>.from(u);
      for (int i = 1; i < rounds; i++) {
        u = hmac.convert(u).bytes;
        for (int j = 0; j < acc.length; j++) {
          acc[j] ^= u[j];
        }
      }
      out.addAll(acc);
      block++;
    }
    return base64Encode(out.sublist(0, 32));
  }

  /// A fresh salt and hash for a new password.
  static PasswordHash of(String password) {
    final String salt = newSalt();
    return PasswordHash(salt: salt, hash: derive(password, salt));
  }

  /// Whether [password] is the one this hash was made from.
  bool matches(String password) => derive(password, salt) == hash;
}
