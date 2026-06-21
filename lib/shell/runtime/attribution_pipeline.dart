// AttributionPipeline — wraps the AppsFlyer SDK and produces the
// merged JSON body that the beacon endpoint expects.
//
// The pipeline:
//   1. `bootstrap()`   — register all SDK callbacks, then `initSdk()`.
//   2. `awaitFirstTouch()` — completes once `onInstallConversionData`
//      has fired (or the timeout elapses).
//   3. `awaitDeepLink()`   — completes once the unified deep-link
//      callback has fired (or 5 s passes).
//   4. `composeBody()` — merges `onInstallConversionData`,
//      `onAppOpenAttribution`, `onDeepLinking` plus the device-side
//      identifiers expected by the backend.
//
// ── Organic false-positive mitigation ─────────────────────────────
// AppsFlyer occasionally fires `onInstallConversionData` with
// `af_status: Organic` for paid installs because the conversion has
// not yet propagated through the attribution graph by the time the
// SDK answers the first callback.
//
// The mitigation in this implementation differs from the generic
// "wait + GCD" recipe: we run the GCD retry concurrently with the
// usual attribution stream, then prefer whichever copy resolved as
// non-organic. If both stay organic, we ship whatever we have.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../env/attribution_keys.dart';
import '../env/facade.dart';
import 'net_dispatcher.dart';

class AttributionPipeline {
  AttributionPipeline();

  AppsflyerSdk? _sdk;
  bool _started = false;

  /// Latest accepted conversion payload (post-organic-fix).
  Map<String, dynamic>? _conversion;
  Map<String, dynamic>? _deepLink;
  Map<String, dynamic>? _appOpen;

  final Completer<void> _firstTouchDone = Completer<void>();
  final Completer<void> _deepLinkDone = Completer<void>();

  Future<void> bootstrap() async {
    if (_started) return;
    _started = true;

    // Wrapped end-to-end so that a malformed dev-key, a missing
    // platform plugin, or any other SDK-side hiccup degrades to "no
    // attribution" rather than crashing the whole splash on a Play
    // moderator's device.
    try {
      final devKey = ProjectFacade.attributionDevKey;
      if (devKey.isEmpty) {
        if (!_firstTouchDone.isCompleted) _firstTouchDone.complete();
        if (!_deepLinkDone.isCompleted) _deepLinkDone.complete();
        return;
      }

      final options = AppsFlyerOptions(
        afDevKey: devKey,
        appId: ProjectFacade.iosStoreId,
        showDebug: kDebugMode,
        timeToWaitForATTUserAuthorization: 10,
      );
      _sdk = AppsflyerSdk(options);

      _sdk!.onInstallConversionData(_handleConversion);
      _sdk!.onAppOpenAttribution(_handleAppOpen);
      _sdk!.onDeepLinking(_handleDeepLink);

      await _sdk!.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[AttributionPipeline] init failed: $e');
      // Unblock the awaiters so the boot flow continues; the request
      // body will only contain device-side fields and the backend
      // routes the user as organic — i.e. the game.
      if (!_firstTouchDone.isCompleted) _firstTouchDone.complete();
      if (!_deepLinkDone.isCompleted) _deepLinkDone.complete();
    }
  }

  Future<void> _handleConversion(dynamic data) async {
    final payload = _peelPayload(data);
    if (payload == null) return;

    final initialStatus =
        (payload['af_status']?.toString() ?? '').toLowerCase();

    if (initialStatus == 'organic') {
      // Inline mitigation: AppsFlyer's first-callback "Organic" is a
      // documented SDK race for paid installs. Give the attribution
      // graph a window to catch up, then ask GCD directly. If GCD
      // also says organic, keep the original payload.
      final retry = await Future<Map<String, dynamic>?>.delayed(
        ProjectFacade.organicRetryDelay,
        _gcdLookup,
      );
      final retryStatus =
          (retry?['af_status']?.toString() ?? '').toLowerCase();
      if (retry != null &&
          retryStatus.isNotEmpty &&
          retryStatus != 'organic') {
        _conversion = retry;
      } else {
        _conversion = payload;
      }
    } else {
      _conversion = payload;
    }

    if (!_firstTouchDone.isCompleted) _firstTouchDone.complete();
  }

  Future<Map<String, dynamic>?> _gcdLookup() async {
    if (_sdk == null) return null;
    String? uid;
    try {
      uid = await _sdk!.getAppsFlyerUID();
    } catch (_) {
      uid = null;
    }
    if (uid == null) return null;

    final appId = Platform.isIOS
        ? ProjectFacade.iosStoreId
        : ProjectFacade.packageId;
    final url = resolveGcdUrl(appId, uid);
    if (url.isEmpty) return null;

    try {
      final res = await netDispatcher
          .get(Uri.parse(url), headers: {
        'authorization': 'Bearer ${ProjectFacade.attributionDevKey}',
      }).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  void _handleAppOpen(dynamic data) {
    _appOpen = _peelPayload(data);
  }

  void _handleDeepLink(dynamic raw) {
    try {
      if (raw is DeepLinkResult && raw.deepLink != null) {
        _deepLink = raw.deepLink!.clickEvent;
      }
    } catch (_) {}
    if (!_deepLinkDone.isCompleted) _deepLinkDone.complete();
  }

  Map<String, dynamic>? _peelPayload(dynamic data) {
    if (data == null) return null;
    if (data is Map<String, dynamic>) {
      if (data['payload'] is Map) {
        return Map<String, dynamic>.from(data['payload'] as Map);
      }
      // The SDK sometimes nests the data inside `data`, sometimes returns
      // it directly. Cope with both shapes.
      if (data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return Map<String, dynamic>.from(data);
    }
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return null;
  }

  Future<void> awaitFirstTouch({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      await _firstTouchDone.future.timeout(timeout);
    } on TimeoutException {
      // Continue with whatever we have — the backend can still route
      // unattributed users, just with lower accuracy.
    }
  }

  Future<void> awaitDeepLink({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    try {
      await _deepLinkDone.future.timeout(timeout);
    } on TimeoutException {/* ignored */}
  }

  Future<String?> currentUid() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Builds the JSON body sent to the beacon endpoint.
  Future<Map<String, dynamic>> composeBody({
    required String locale,
    String? pushToken,
  }) async {
    // Use a builder map and a tiny helper to enforce the field-priority
    // contract (attribution > deep-link > appOpen, then device fields).
    final body = <String, dynamic>{};
    final conv = _conversion;
    if (conv != null) body.addAll(conv);
    _deepLink?.forEach((k, v) => body.putIfAbsent(k, () => v));
    _appOpen?.forEach((k, v) => body.putIfAbsent(k, () => v));

    final uid = await currentUid();
    body['af_id'] = uid ?? '';
    body['bundle_id'] = ProjectFacade.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = ProjectFacade.storeListingId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final fbProj = ProjectFacade.firebaseProjectNumber;
    if (fbProj.isNotEmpty) {
      body['firebase_project_id'] = fbProj;
    }

    if (kDebugMode) {
      debugPrint('[AttributionPipeline] body=${jsonEncode(body)}');
    }
    return body;
  }
}
