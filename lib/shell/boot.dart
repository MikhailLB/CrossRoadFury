// boot.dart — process entry point. Performs the small handful of
// global setup steps that must happen before the shell renders, then
// hands control to ShellApp.

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'runtime/attribution_pipeline.dart';
import 'runtime/beacon_runtime.dart';
import 'runtime/link_probe.dart';
import 'runtime/net_dispatcher.dart';
import 'runtime/push_relay.dart';
import 'runtime/store_box.dart';
import 'shell_app.dart';
import 'state/runtime_mode.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Every platform-side init is wrapped — a Play-moderator device
  // running an old emulator image, a stripped Play Services build,
  // or a corp-managed phone with restrictive policies must never
  // crash the splash. If anything fails, the user falls through to
  // the bundled game.

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      androidProvider: kDebugMode
          ? AndroidProvider.debug
          : AndroidProvider.playIntegrity,
    );
  } catch (_) {/* push + beacon become silently optional */}

  // Both orientations are allowed during the splash + WebView phase.
  // Game flow re-locks to landscape inside `GameHandoffPage`.
  try {
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
  } catch (_) {/* very old Android: leave the system defaults */}

  // The HTTP UA resolves before any service makes a request — its
  // own implementation is already crash-safe (defaults to a Pixel-8
  // string when device-info fails), but wrap defensively anyway.
  try {
    await netDispatcher.warmUp();
  } catch (_) {/* fallback UA is set inside warmUp */}

  final store = await StoreBox.open();
  final linkProbe = LinkProbe();
  final attribution = AttributionPipeline();
  final beacon = BeaconRuntime(store);
  final pushRelay = PushRelay(store);

  // Returning users that the backend has classified as "standalone"
  // never need the gray flow again — skip BootGatePage entirely so
  // there is only ONE loading screen on the way to the game (the
  // existing LoadingScreen inside GameHandoffPage).
  final bypassGate = store.readMode() == RuntimeMode.standalone;

  runApp(ShellApp(
    store: store,
    linkProbe: linkProbe,
    attribution: attribution,
    beacon: beacon,
    pushRelay: pushRelay,
    bypassGate: bypassGate,
  ));
}
