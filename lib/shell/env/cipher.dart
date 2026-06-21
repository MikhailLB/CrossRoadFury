// ─────────────────────────────────────────────────────────────────────
//  CrossroadFury · cipher.dart
//
//  A small, project-unique string deobfuscator. Sensitive constants
//  (config endpoint, attribution dev key, Firebase sender id,
//  user-agent fragments) are stored in the binary as small `<int>`
//  blobs and resolved through `unwrap(...)`.
//
//  Design (different from generic XOR-with-static-key):
//    1. The 24-byte rolling key is derived from the project phrase
//       through FNV-1a, then re-mixed by folding `(i+1) * golden_ratio`
//       into the running hash.
//    2. Each byte position also XORs with `(i & 0x1F)`, so the same
//       plaintext byte produces different ciphertext at different
//       offsets — defeats simple "find repeating XOR key" tools.
//    3. The seed phrase below is unique to Crossroad Fury. **Never
//       reuse it for any other project**; that's the whole point of
//       the per-app fingerprint.
// ─────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'dart:typed_data';

const String _phrase = 'furyfarm.crossroad';

const int _fnvPrime = 0x01000193;
const int _fnvOffset = 0x811C9DC5;
const int _golden = 0x9E3779B9;
const int _keyLen = 24;

final Uint8List _rollingKey = _expandKey();

Uint8List _expandKey() {
  var h = _fnvOffset;
  for (final code in _phrase.codeUnits) {
    h = ((h ^ code) * _fnvPrime) & 0xFFFFFFFF;
  }
  final out = Uint8List(_keyLen);
  for (var i = 0; i < _keyLen; i++) {
    h = ((h ^ ((i + 1) * _golden)) * _fnvPrime) & 0xFFFFFFFF;
    out[i] = ((h >> 13) ^ (h >> 27)) & 0xFF;
  }
  return out;
}

/// Reverses the obfuscation produced by `tool/encode_keys.dart`.
/// Pass the byte arrays straight from `*_keys.dart` files.
String unwrap(List<int> blob) {
  if (blob.isEmpty) return '';
  final out = Uint8List(blob.length);
  for (var i = 0; i < blob.length; i++) {
    out[i] = (blob[i] ^ _rollingKey[i % _keyLen] ^ (i & 0x1F)) & 0xFF;
  }
  return utf8.decode(out, allowMalformed: true);
}
