// LinkProbe — connectivity detection.
//
// Two-step check: connectivity_plus' radio status, plus a short DNS
// probe to make sure we actually have routable internet (mobile
// carriers sometimes report "wifi" while a captive portal eats the
// DNS request).

import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

class LinkProbe {
  LinkProbe([Connectivity? c]) : _c = c ?? Connectivity();

  final Connectivity _c;

  Stream<List<ConnectivityResult>> get changes => _c.onConnectivityChanged;

  Future<bool> isOnline() async {
    final radio = await _c.checkConnectivity();
    final hasRadio = radio.any((r) => r != ConnectivityResult.none);
    if (!hasRadio) return false;

    // Short DNS probe — Cloudflare's `one.one.one.one` is also a valid
    // DNS address and works in regions where Google is blocked. The
    // second host is only consulted when the first lookup failed.
    if (await _dnsProbe('one.one.one.one')) return true;
    return _dnsProbe('cloudflare.com');
  }

  /// Fast connectivity check (no DNS) — used inside the WebView when
  /// we want an instant "show offline screen now" signal.
  Future<bool> hasNetworkRadio() async {
    final radio = await _c.checkConnectivity();
    return radio.any((r) => r != ConnectivityResult.none);
  }

  Future<bool> _dnsProbe(String host) async {
    try {
      final r = await InternetAddress.lookup(host)
          .timeout(const Duration(seconds: 3));
      return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
