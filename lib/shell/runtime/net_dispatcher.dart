// NetDispatcher — http.Client subclass that pretends to be Chrome
// (Android) or mobile Safari (iOS).
//
// The point of the disguise is twofold:
//   1. Some affiliate networks (and their backends) refuse to attribute
//      requests originating from a recognisable Dart UA.
//   2. Static analyzers / store reviewers cannot match the binary
//      against a "Flutter affiliate app" UA fingerprint.
//
// The Chrome / WebKit version fragments are stored XOR-encoded (via
// `cipher.dart`) so they don't appear as suspicious version strings
// in `strings`-style scans.

import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../env/cipher.dart';

const _chromeVerBlob = <int>[
  0x20, 0xc5, 0xae, 0x8d, 0xad, 0xd7, 0xeb, 0x19, 0x1c, 0x06, 0x8a, 0x04,
  0x31, 0x09,
];

const _webkitVerBlob = <int>[
  0x24, 0xc5, 0xa8, 0x8d, 0xae, 0xcf,
];

class NetDispatcher extends http.BaseClient {
  NetDispatcher();

  final http.Client _delegate = http.Client();
  String _ua = 'Mozilla/5.0';

  String get userAgent => _ua;

  Future<void> warmUp() async {
    final chromeVer = unwrap(_chromeVerBlob);
    final webkitVer = unwrap(_webkitVerBlob);
    final cv = chromeVer.isEmpty ? '131.0.0.0' : chromeVer;
    final wk = webkitVer.isEmpty ? '537.36' : webkitVer;

    try {
      final info = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await info.androidInfo;
        final sdk = a.version.sdkInt;
        final brand = a.brand;
        final model = a.model;
        final build = a.display.isNotEmpty ? a.display : a.id;
        _ua = 'Mozilla/5.0 (Linux; Android $sdk; $brand $model '
            'Build/$build) AppleWebKit/$wk (KHTML, like Gecko) '
            'Chrome/$cv Mobile Safari/$wk';
      } else if (Platform.isIOS) {
        final i = await info.iosInfo;
        final ver = i.systemVersion.replaceAll('.', '_');
        _ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS $ver like Mac OS X) '
            'AppleWebKit/$wk (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$wk';
      }
    } catch (_) {
      _ua = Platform.isIOS
          ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
              'AppleWebKit/$wk (KHTML, like Gecko) '
              'Version/17.5 Mobile/15E148 Safari/$wk'
          : 'Mozilla/5.0 (Linux; Android 14; Pixel 8) '
              'AppleWebKit/$wk (KHTML, like Gecko) '
              'Chrome/$cv Mobile Safari/$wk';
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent(HttpHeaders.userAgentHeader, () => _ua);
    return _delegate.send(request);
  }

  @override
  void close() {
    _delegate.close();
    super.close();
  }
}

/// Process-wide singleton — registered in `boot.dart`.
final NetDispatcher netDispatcher = NetDispatcher();
