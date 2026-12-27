import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// The cipher applied to a message body before it is written to the device.
///
/// One interface, one place: swapping this for the server's own encryption
/// later touches nothing that stores or reads a message.
abstract class ChatCipher {
  String encrypt(String plain);
  String decrypt(String stored);
}

/// A keyed stream cipher over the device's own key.
///
/// What it is: the body is XORed with a keystream derived from a device key by
/// SHA-256, and stored as base64. What it is not: end-to-end encryption, and
/// not a substitute for the server encrypting at rest with keys the device
/// never holds. The key lives on this device, so anyone holding the device and
/// the key file could read the thread; the point today is that the bodies are
/// not sitting in storage as plain text, and that the seam for real encryption
/// is one file.
class LocalChatCipher implements ChatCipher {
  LocalChatCipher(this.key);

  final String key;

  /// A secure random source where the platform has one. Some targets (the web
  /// preview among them) refuse `Random.secure()`, and a thread that cannot be
  /// written at all is worse than one keyed from a weaker source.
  static final Random _rng = _secureOrFallback();

  static Random _secureOrFallback() {
    try {
      return Random.secure();
    } on Object {
      // Some targets refuse a secure source; a thread that cannot be written at
      // all is worse than one keyed from a weaker source.
      return Random(DateTime.now().microsecondsSinceEpoch);
    }
  }

  Uint8List _keystream(int length, int nonce) {
    final BytesBuilder out = BytesBuilder();
    int counter = 0;
    while (out.length < length) {
      final List<int> block = sha256
          .convert(utf8.encode('$key:$nonce:$counter'))
          .bytes;
      out.add(block);
      counter++;
    }
    return Uint8List.fromList(out.toBytes().sublist(0, length));
  }

  @override
  String encrypt(String plain) {
    final List<int> data = utf8.encode(plain);
    // 2^31 - 1, not 2^32: on the web an int is 32-bit, so `1 << 32` is zero
    // and the nonce call throws. A smaller range is plenty for a per-message
    // nonce and works everywhere.
    final int nonce = _rng.nextInt(0x7fffffff);
    final Uint8List stream = _keystream(data.length, nonce);
    final List<int> mixed = <int>[
      for (int i = 0; i < data.length; i++) data[i] ^ stream[i],
    ];
    return 'v1:$nonce:${base64Encode(mixed)}';
  }

  @override
  String decrypt(String stored) {
    final List<String> parts = stored.split(':');
    if (parts.length != 3 || parts.first != 'v1') {
      return '';
    }
    final int? nonce = int.tryParse(parts[1]);
    if (nonce == null) {
      return '';
    }
    List<int> data;
    try {
      data = base64Decode(parts[2]);
    } on FormatException {
      return '';
    }
    final Uint8List stream = _keystream(data.length, nonce);
    return utf8.decode(<int>[
      for (int i = 0; i < data.length; i++) data[i] ^ stream[i],
    ], allowMalformed: true);
  }
}
