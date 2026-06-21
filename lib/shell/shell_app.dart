// ShellApp — root MaterialApp owned by the shell.
//
// The shell decides which page is the home widget based on a single
// boolean: returning standalone users go straight to the game so
// they never see two loading screens, while everyone else starts at
// BootGatePage and runs through the gray-flow handshake.
//
// The State also re-implements the lifecycle behaviour the original
// `_CrossroadFuryAppState` had (pause / resume the SoLoud music when
// the app goes background → foreground). The audio methods are no-op
// before AudioService is initialized so the listener is safe even on
// the gray-flow code path.

import 'package:flutter/material.dart';

import '../core/audio_service.dart';
import '../core/theme.dart';
import 'env/facade.dart';
import 'pages/boot_gate_page.dart';
import 'pages/game_handoff_page.dart';
import 'runtime/attribution_pipeline.dart';
import 'runtime/beacon_runtime.dart';
import 'runtime/link_probe.dart';
import 'runtime/push_relay.dart';
import 'runtime/store_box.dart';

class ShellApp extends StatefulWidget {
  const ShellApp({
    super.key,
    required this.store,
    required this.linkProbe,
    required this.attribution,
    required this.beacon,
    required this.pushRelay,
    this.bypassGate = false,
  });

  final StoreBox store;
  final LinkProbe linkProbe;
  final AttributionPipeline attribution;
  final BeaconRuntime beacon;
  final PushRelay pushRelay;

  /// When true, the home widget is `GameHandoffPage` directly — no
  /// BootGatePage between the splash and the game's LoadingScreen.
  final bool bypassGate;

  @override
  State<ShellApp> createState() => _ShellAppState();
}

class _ShellAppState extends State<ShellApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        AudioService.instance.resumeFromBackground();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        AudioService.instance.pauseForBackground();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: ProjectFacade.displayName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: widget.bypassGate
          ? const GameHandoffPage()
          : BootGatePage(
              store: widget.store,
              linkProbe: widget.linkProbe,
              attribution: widget.attribution,
              beacon: widget.beacon,
              pushRelay: widget.pushRelay,
            ),
    );
  }
}
