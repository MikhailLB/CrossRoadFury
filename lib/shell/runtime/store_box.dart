// StoreBox — persistence facade used by the shell runtime.
//
// Two backing stores, picked per the sensitivity of the value:
//   • SharedPreferences  — flags, timestamps, mode tag.
//   • FlutterSecureStorage — saved partner URL, push deep-link URL.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/runtime_mode.dart';

class StoreBox {
  StoreBox._(this._prefs, this._secure);

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  // Keys are intentionally short and opaque — no obvious "url" labels
  // that show up nicely in `strings`-on-the-binary forensics.
  static const _kMode = 'cf_runtime_mode';
  static const _kSavedUrl = 'cf_landing_blob';
  static const _kSavedUrlExpiry = 'cf_landing_ttl';
  static const _kPushSnoozeUntil = 'cf_promo_until';
  static const _kPushAuthorized = 'cf_promo_done';
  static const _kPushOsRefused = 'cf_promo_locked';
  static const _kInboundUrl = 'cf_inbound_blob';

  static Future<StoreBox> open() async {
    final prefs = await SharedPreferences.getInstance();
    return StoreBox._(prefs, const FlutterSecureStorage());
  }

  // ── Runtime mode ─────────────────────────────────────────────────
  RuntimeMode readMode() => RuntimeMode.parse(_prefs.getString(_kMode));

  Future<void> writeMode(RuntimeMode mode) =>
      _prefs.setString(_kMode, mode.tag);

  // ── Persisted partner URL (secure) ───────────────────────────────
  Future<String?> readSavedUrl() => _secure.read(key: _kSavedUrl);

  Future<void> writeSavedUrl(String url) =>
      _secure.write(key: _kSavedUrl, value: url);

  int? readSavedUrlExpiry() => _prefs.getInt(_kSavedUrlExpiry);

  Future<void> writeSavedUrlExpiry(int unixSeconds) =>
      _prefs.setInt(_kSavedUrlExpiry, unixSeconds);

  bool isSavedUrlExpired() {
    final exp = readSavedUrlExpiry();
    if (exp == null) return true;
    return DateTime.now().millisecondsSinceEpoch ~/ 1000 >= exp;
  }

  // ── Push promo screen ────────────────────────────────────────────
  bool isPushAuthorized() => _prefs.getBool(_kPushAuthorized) ?? false;

  Future<void> markPushAuthorized(bool granted) =>
      _prefs.setBool(_kPushAuthorized, granted);

  /// Set when the OS dialog was shown and the user denied — Android
  /// will silently ignore further `requestPermission()` calls so we
  /// must not bother the user again.
  bool isPushOsLocked() => _prefs.getBool(_kPushOsRefused) ?? false;

  Future<void> markPushOsLocked() =>
      _prefs.setBool(_kPushOsRefused, true);

  int? pushSnoozeUntil() => _prefs.getInt(_kPushSnoozeUntil);

  Future<void> snoozePushPromo(int unixSeconds) =>
      _prefs.setInt(_kPushSnoozeUntil, unixSeconds);

  /// Combined gate used by [BootGatePage] — encapsulates the three
  /// states (granted / OS-locked / snoozed) into one boolean.
  bool shouldPresentPushPromo() {
    if (isPushAuthorized()) return false;
    if (isPushOsLocked()) return false;
    final until = pushSnoozeUntil();
    if (until == null) return true;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return nowSec >= until;
  }

  // ── Push deep-link URL (one-shot, secure) ────────────────────────
  Future<String?> readInboundUrl() => _secure.read(key: _kInboundUrl);

  Future<void> writeInboundUrl(String? url) async {
    if (url == null) {
      await _secure.delete(key: _kInboundUrl);
    } else {
      await _secure.write(key: _kInboundUrl, value: url);
    }
  }

  Future<String?> consumeInboundUrl() async {
    final url = await readInboundUrl();
    if (url != null) {
      await _secure.delete(key: _kInboundUrl);
    }
    return url;
  }
}
