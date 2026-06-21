// ignore_for_file: avoid_print
// Run with: `dart run tool/encode_keys.dart`
//
// Produces XOR-encoded byte arrays for every secret in the project.
// Paste the output into:
//   • lib/shell/env/beacon_keys.dart      — host + path
//   • lib/shell/env/attribution_keys.dart — dev key, fb project, gcd
//   • lib/shell/runtime/net_dispatcher.dart — chrome / webkit version
//
// IMPORTANT: never run this through PowerShell `foreach` — Windows
// integers overflow at 32 bits and produce garbage byte values. The
// Dart VM uses arbitrary-precision math and is the safe path.

import 'dart:convert';
import 'dart:typed_data';

const String _phrase = 'furyfarm.crossroad';
const int _fnvPrime = 0x01000193;
const int _fnvOffset = 0x811C9DC5;
const int _golden = 0x9E3779B9;
const int _keyLen = 24;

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

final Uint8List _key = _expandKey();

List<int> encode(String s) {
  final bytes = utf8.encode(s);
  return List<int>.generate(
    bytes.length,
    (i) => (bytes[i] ^ _key[i % _keyLen] ^ (i & 0x1F)) & 0xFF,
  );
}

String decode(List<int> data) {
  final out = Uint8List(data.length);
  for (var i = 0; i < data.length; i++) {
    out[i] = (data[i] ^ _key[i % _keyLen] ^ (i & 0x1F)) & 0xFF;
  }
  return utf8.decode(out);
}

String _format(List<int> arr) {
  final sb = StringBuffer();
  for (var i = 0; i < arr.length; i += 12) {
    final chunk = arr.skip(i).take(12);
    sb.write('  ');
    sb.write(chunk.map((b) => '0x${b.toRadixString(16).padLeft(2, '0')}').join(', '));
    sb.write(',\n');
  }
  return sb.toString();
}

void main() {
  // ── EDIT THESE plaintext values, then re-run. ─────────────────────
  const Map<String, String> plaintext = {
    'BEACON_HOST': 'https://crossroadfury.com',
    'BEACON_PATH': '/config.php',
    'AF_DEV_KEY': '9VHH5L95SCwmepaKisLu7d',
    'FB_PROJECT_NUM': '1095621353242',
    'GCD_HOST': 'https://gcdsdk.appsflyer.com',
    'GCD_PATH': '/install_data/v4.0/',
    'CHROME_VER': '131.0.6778.264',
    'WEBKIT_VER': '537.36',
  };

  for (final entry in plaintext.entries) {
    final encoded = encode(entry.value);
    final round = decode(encoded);
    if (round != entry.value) {
      throw StateError('roundtrip mismatch for ${entry.key}: got "$round"');
    }
    final id = entry.key.toLowerCase();
    print('// ${entry.key} = ${entry.value}');
    print('const _$id = <int>[');
    print(_format(encoded));
    print('];\n');
  }
}
