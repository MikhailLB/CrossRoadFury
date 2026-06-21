// PushRelay — Firebase Messaging shim plus a local notification
// presenter for the foreground state.
//
// Three URL routes are distinguished, mirroring the TZ requirement:
//
//   • COLD START tap (app was killed):
//       Firebase exposes `getInitialMessage()` once on boot. The URL
//       is persisted via `StoreBox.writeInboundUrl()` so the boot
//       gate picks it up on next launch.
//
//   • WARM tap (app was backgrounded → foregrounded):
//       `onMessageOpenedApp`. We do NOT persist the URL — it is a
//       one-shot, so we deliver it through the `onInboundUrl`
//       callback and let the active page handle it (typically the
//       BrowserShellPage swaps the WebView's source URL).
//
//   • FOREGROUND delivery:
//       `onMessage` — Android needs us to render a local notification
//       manually. Tapping the local notification triggers the same
//       in-memory callback as the warm tap.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'net_dispatcher.dart';
import 'store_box.dart';

const String _channelId = 'cf_push_inbox';
const String _channelTitle = 'Crossroad Fury push';
const String _channelDescription = 'Notifications about the partner pages';

@pragma('vm:entry-point')
Future<void> _backgroundHandler(RemoteMessage msg) async {
  // We deliberately keep this empty — the OS handles the actual
  // banner, and our cold-start logic captures the URL on next launch.
}

class PushRelay {
  PushRelay(this._store);

  final StoreBox _store;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  FirebaseMessaging? _fm;
  bool _ready = false;
  String? _token;

  /// Fired by warm taps and by foreground notification taps. Receivers
  /// (typically BrowserShellPage) should load the URL into the active
  /// WebView. Do NOT persist — those URLs are single-use.
  void Function(String url)? onInboundUrl;

  /// Fired when the FCM token rotates. Used by the boot gate to
  /// re-POST the beacon body so the backend always has the freshest
  /// push target.
  void Function(String newToken)? onTokenRotation;

  String? get token => _token;

  Future<void> bootstrap() async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
    } catch (_) {
      // Firebase config missing → push is silently disabled, the rest
      // of the app continues to function.
      return;
    }

    _fm = FirebaseMessaging.instance;
    FirebaseMessaging.onBackgroundMessage(_backgroundHandler);

    await _initLocalSurface();

    try {
      _token = await _fm!.getToken();
    } catch (_) {/* leave null */}
    _fm!.onTokenRefresh.listen((t) {
      _token = t;
      onTokenRotation?.call(t);
    });

    FirebaseMessaging.onMessage.listen(_onForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

    final initial = await _fm!.getInitialMessage();
    if (initial != null) await _onColdTap(initial);

    _ready = true;
  }

  Future<void> _initLocalSurface() async {
    const androidInit =
        AndroidInitializationSettings('@drawable/ic_notification');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _local.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (resp) {
        if (resp.payload == null || resp.payload!.isEmpty) return;
        try {
          final m = jsonDecode(resp.payload!) as Map<String, dynamic>;
          final url = m['url'] as String?;
          if (url != null && url.isNotEmpty) onInboundUrl?.call(url);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelTitle,
          description: _channelDescription,
          importance: Importance.high,
        ),
      );
    }
  }

  Future<void> _onForeground(RemoteMessage msg) async {
    if (!Platform.isAndroid) return; // iOS shows its own banner.
    final n = msg.notification;
    if (n == null) return;

    AndroidNotificationDetails details;
    final imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final bytes = await _fetchImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          _channelId,
          _channelTitle,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      } else {
        details = const AndroidNotificationDetails(
          _channelId,
          _channelTitle,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
        );
      }
    } else {
      details = const AndroidNotificationDetails(
        _channelId,
        _channelTitle,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@drawable/ic_notification',
      );
    }

    final payload =
        msg.data.isNotEmpty ? jsonEncode(msg.data) : null;
    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: payload,
    );
  }

  Future<void> _onColdTap(RemoteMessage msg) async {
    final url = msg.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      await _store.writeInboundUrl(url);
    }
  }

  void _onWarmTap(RemoteMessage msg) {
    final url = msg.data['url'] as String?;
    if (url != null && url.isNotEmpty) onInboundUrl?.call(url);
  }

  Future<Uint8List?> _fetchImage(String url) async {
    try {
      final r = await netDispatcher
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) return r.bodyBytes;
    } catch (_) {}
    return null;
  }

  /// Asks the user for the system permission. On Android 13+ this
  /// produces the standard system dialog the first time it's called.
  /// If the user denies, we mark the OS-locked flag in StoreBox so
  /// the promo screen doesn't re-prompt forever (Android won't show
  /// the dialog a second time anyway).
  Future<bool> requestPermission() async {
    final fm = _fm;
    if (fm == null) return false;
    final settings = await fm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    final granted =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
    await _store.markPushAuthorized(granted);
    if (!granted &&
        settings.authorizationStatus == AuthorizationStatus.denied) {
      await _store.markPushOsLocked();
    }
    if (kDebugMode) {
      debugPrint('[PushRelay] requestPermission → $granted '
          '(${settings.authorizationStatus})');
    }
    return granted;
  }
}
