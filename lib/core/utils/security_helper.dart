import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// مساعد الأمان والتشفير لحماية رمز PIN وإجابات الأمان
class SecurityHelper {
  static final Random _secureRandom = Random.secure();

  /// توليد Salt عشوائي آمن بطول محدد
  static String generateSalt([int length = 16]) {
    final values = List<int>.generate(length, (_) => _secureRandom.nextInt(256));
    return values.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// تشفير رمز PIN باستخدام SHA-256 مع Salt
  static String hashPin(String pin, String salt) {
    final normalized = pin.trim();
    return _sha256Hex('$salt:$normalized');
  }

  /// تشفير إجابة سؤال الأمان بعد تنظيف المسافات وتوحيد الحروف
  static String hashAnswer(String answer, String salt) {
    final normalized = answer.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return _sha256Hex('$salt:$normalized');
  }

  /// التحقق من صحة PIN بمقارنة ثابتة الوقت لمنع هجمات التوقيت
  static bool verifyPin({
    required String inputPin,
    required String salt,
    required String expectedHash,
  }) {
    if (inputPin.trim().isEmpty || salt.isEmpty || expectedHash.isEmpty) {
      return false;
    }
    final computed = hashPin(inputPin, salt);
    return constantTimeEquals(computed, expectedHash);
  }

  /// التحقق من صحة إجابة سؤال الأمان
  static bool verifyAnswer({
    required String inputAnswer,
    required String salt,
    required String expectedHash,
  }) {
    if (inputAnswer.trim().isEmpty || salt.isEmpty || expectedHash.isEmpty) {
      return false;
    }
    final computed = hashAnswer(inputAnswer, salt);
    return constantTimeEquals(computed, expectedHash);
  }

  /// مقارنة نصين في وقت ثابت (Constant-Time String Comparison) لمنع الـ Timing Attacks
  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) {
      return false;
    }
    int result = 0;
    for (int i = 0; i < a.length; i++) {
      result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return result == 0;
  }

  // -------------------------------------------------------------
  // محرك خوارزمية التشفير القياسية SHA-256 (FIPS 180-4) بلغة Dart
  // -------------------------------------------------------------
  static String _sha256Hex(String input) {
    final bytes = utf8.encode(input);
    final digest = _computeSha256(bytes);
    return digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static List<int> _computeSha256(List<int> message) {
    final k = const <int>[
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
      0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
      0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
      0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
      0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
      0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ];

    int h0 = 0x6a09e667;
    int h1 = 0xbb67ae85;
    int h2 = 0x3c6ef372;
    int h3 = 0xa54ff53a;
    int h4 = 0x510e527f;
    int h5 = 0x9b05688c;
    int h6 = 0x1f83d9ab;
    int h7 = 0x5be0cd19;

    // Padding message
    final msgLength = message.length;
    final bitLength = msgLength * 8;
    final padLength = (msgLength + 9 + 63) & ~63;
    final padded = Uint8List(padLength);
    padded.setRange(0, msgLength, message);
    padded[msgLength] = 0x80;

    // Append 64-bit big-endian length
    final byteData = ByteData.sublistView(padded);
    byteData.setUint64(padLength - 8, bitLength, Endian.big);

    final w = Int32List(64);

    for (int offset = 0; offset < padLength; offset += 64) {
      for (int i = 0; i < 16; i++) {
        w[i] = byteData.getInt32(offset + i * 4, Endian.big);
      }

      for (int i = 16; i < 64; i++) {
        final s0 = _rotr32(w[i - 15], 7) ^ _rotr32(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr32(w[i - 2], 17) ^ _rotr32(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF;
      }

      int a = h0;
      int b = h1;
      int c = h2;
      int d = h3;
      int e = h4;
      int f = h5;
      int g = h6;
      int h = h7;

      for (int i = 0; i < 64; i++) {
        final s1 = _rotr32(e, 6) ^ _rotr32(e, 11) ^ _rotr32(e, 25);
        final ch = (e & f) ^ ((~e) & g);
        final temp1 = (h + s1 + ch + k[i] + w[i]) & 0xFFFFFFFF;
        final s0 = _rotr32(a, 2) ^ _rotr32(a, 13) ^ _rotr32(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xFFFFFFFF;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xFFFFFFFF;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xFFFFFFFF;
      }

      h0 = (h0 + a) & 0xFFFFFFFF;
      h1 = (h1 + b) & 0xFFFFFFFF;
      h2 = (h2 + c) & 0xFFFFFFFF;
      h3 = (h3 + d) & 0xFFFFFFFF;
      h4 = (h4 + e) & 0xFFFFFFFF;
      h5 = (h5 + f) & 0xFFFFFFFF;
      h6 = (h6 + g) & 0xFFFFFFFF;
      h7 = (h7 + h) & 0xFFFFFFFF;
    }

    final out = Uint8List(32);
    final outData = ByteData.sublistView(out);
    outData.setUint32(0, h0, Endian.big);
    outData.setUint32(4, h1, Endian.big);
    outData.setUint32(8, h2, Endian.big);
    outData.setUint32(12, h3, Endian.big);
    outData.setUint32(16, h4, Endian.big);
    outData.setUint32(20, h5, Endian.big);
    outData.setUint32(24, h6, Endian.big);
    outData.setUint32(28, h7, Endian.big);

    return out;
  }

  static int _rotr32(int x, int n) {
    return ((x >>> n) | (x << (32 - n))) & 0xFFFFFFFF;
  }
}
