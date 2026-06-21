// BootGatePage — first widget the user ever sees. It runs the
// gray-flow state machine and routes to one of:
//
//   • BrowserShellPage      — partner URL accepted (gray mode).
//   • PushInvitePage → BrowserShellPage — same, but we ask for push
//                            permission first.
//   • OfflineNoticePage     — first launch, no internet.
//   • GameHandoffPage       — backend declined, run the bundled game.
//
// State transitions (handshake → relayed | standalone) are sticky:
// the backend owns the conversion verdict; the client never flips
// `standalone` back to `relayed` on its own.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/app_assets.dart';
import '../../core/theme.dart';
import '../runtime/attribution_pipeline.dart';
import '../runtime/beacon_runtime.dart';
import '../runtime/link_probe.dart';
import '../runtime/push_relay.dart';
import '../runtime/store_box.dart';
import '../state/runtime_mode.dart';
import 'browser_shell_page.dart' deferred as browser;
import 'game_handoff_page.dart';
import 'offline_notice_page.dart';
import 'push_invite_page.dart';

class BootGatePage extends StatefulWidget {
  const BootGatePage({
    super.key,
    required this.store,
    required this.linkProbe,
    required this.attribution,
    required this.beacon,
    required this.pushRelay,
  });

  final StoreBox store;
  final LinkProbe linkProbe;
  final AttributionPipeline attribution;
  final BeaconRuntime beacon;
  final PushRelay pushRelay;

  @override
  State<BootGatePage> createState() => _BootGatePageState();
}

class _BootGatePageState extends State<BootGatePage>
    with SingleTickerProviderStateMixin {
  bool _routed = false;
  double _progress = 0.05;
  late final AnimationController _dotsCtrl;

  @override
  void initState() {
    super.initState();
    _dotsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    widget.pushRelay.onTokenRotation = _onPushTokenRotation;
    unawaited(_orchestrate());
  }

  @override
  void dispose() {
    _dotsCtrl.dispose();
    widget.pushRelay.onTokenRotation = null;
    super.dispose();
  }

  Future<void> _orchestrate() async {
    await widget.pushRelay.bootstrap().catchError((_) {});

    final mode = widget.store.readMode();
    switch (mode) {
      case RuntimeMode.handshake:
        await _runFirstLaunch();
        break;
      case RuntimeMode.relayed:
        await _runWarmRelayed();
        break;
      case RuntimeMode.standalone:
        await _runStandaloneBoot();
        break;
    }
  }

  Future<void> _runFirstLaunch() async {
    _bumpProgress(0.1);
    final online = await widget.linkProbe.isOnline();
    if (!online) {
      _gotoOffline(firstLaunch: true);
      return;
    }

    _bumpProgress(0.25);
    await widget.attribution.bootstrap().catchError((_) {});
    await Future.wait<void>([
      widget.attribution.awaitFirstTouch(),
      widget.attribution.awaitDeepLink(),
    ]);

    _bumpProgress(0.7);
    final body = await widget.attribution.composeBody(
      locale: _currentLocale(),
      pushToken: widget.pushRelay.token,
    );
    final reply = await widget.beacon.dispatch(body);

    _bumpProgress(0.95);
    if (reply.accepted && reply.url != null && reply.url!.isNotEmpty) {
      await widget.store.writeMode(RuntimeMode.relayed);
      _bumpProgress(1.0);
      await Future.delayed(const Duration(milliseconds: 350));
      _gotoBrowser(reply.url!);
    } else {
      await widget.store.writeMode(RuntimeMode.standalone);
      _bumpProgress(1.0);
      await Future.delayed(const Duration(milliseconds: 200));
      _gotoGame();
    }
  }

  Future<void> _runWarmRelayed() async {
    _bumpProgress(0.15);
    final online = await widget.linkProbe.isOnline();
    if (!online) {
      _gotoOffline(firstLaunch: false);
      return;
    }

    // Push deep-link URL takes priority over everything else — it's
    // a one-shot, cold-start cargo.
    final pushed = await widget.store.consumeInboundUrl();
    if (pushed != null && pushed.isNotEmpty) {
      _bumpProgress(1.0);
      _gotoBrowser(pushed);
      return;
    }

    final saved = await widget.store.readSavedUrl();

    _bumpProgress(0.4);
    await widget.attribution.bootstrap().catchError((_) {});
    await Future.wait<void>([
      widget.attribution.awaitFirstTouch(
          timeout: const Duration(seconds: 10)),
      widget.attribution.awaitDeepLink(),
    ]);

    _bumpProgress(0.75);
    final body = await widget.attribution.composeBody(
      locale: _currentLocale(),
      pushToken: widget.pushRelay.token,
    );
    final reply = await widget.beacon.dispatch(body);

    _bumpProgress(0.97);
    await Future.delayed(const Duration(milliseconds: 300));

    if (reply.accepted && reply.url != null && reply.url!.isNotEmpty) {
      _gotoBrowser(reply.url!);
      return;
    }
    if (saved != null && saved.isNotEmpty) {
      _gotoBrowser(saved);
      return;
    }
    _gotoOffline(firstLaunch: false);
  }

  Future<void> _runStandaloneBoot() async {
    // We only reach this branch for first-launch users that the
    // backend declined right after the handshake. Returning users
    // skip BootGatePage entirely (see boot.dart).
    _bumpProgress(0.6);
    await Future.delayed(const Duration(milliseconds: 250));
    _bumpProgress(1.0);
    _gotoGame();
  }

  Future<void> _onPushTokenRotation(String newToken) async {
    // When FCM rotates the token, refresh the backend so push targeting
    // stays accurate. This is best-effort: failure is silent.
    try {
      final body = await widget.attribution.composeBody(
        locale: _currentLocale(),
        pushToken: newToken,
      );
      await widget.beacon.dispatch(body);
    } catch (_) {}
  }

  String _currentLocale() => Platform.localeName.replaceAll('-', '_');

  // ── Navigation ───────────────────────────────────────────────────

  void _gotoOffline({required bool firstLaunch}) {
    if (_routed) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OfflineNoticePage(
          rebuilder: (_) => BootGatePage(
            store: widget.store,
            linkProbe: widget.linkProbe,
            attribution: widget.attribution,
            beacon: widget.beacon,
            pushRelay: widget.pushRelay,
          ),
        ),
      ),
    );
  }

  Future<void> _gotoBrowser(String url) async {
    if (_routed) return;
    _routed = true;

    await browser.loadLibrary();
    if (!mounted) return;

    if (widget.store.shouldPresentPushPromo()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PushInvitePage(
            store: widget.store,
            pushRelay: widget.pushRelay,
            linkProbe: widget.linkProbe,
            partnerUrl: url,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => browser.BrowserShellPage(
            url: url,
            store: widget.store,
            pushRelay: widget.pushRelay,
            linkProbe: widget.linkProbe,
          ),
        ),
      );
    }
  }

  void _gotoGame() {
    if (_routed) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const GameHandoffPage()),
    );
  }

  void _bumpProgress(double v) {
    if (!mounted) return;
    setState(() => _progress = v);
  }

  // ── UI ───────────────────────────────────────────────────────────
  // Visually identical to the existing `LoadingScreen`: same artwork
  // backdrop, the same animated "Loading..." caption, the same
  // green-to-gold progress pill. Picking the same look means that
  // the transition from BootGatePage → GameHandoffPage's LoadingScreen
  // (in standalone first-launch case) feels continuous rather than
  // showing two distinct loading screens back-to-back.

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: OrientationBuilder(
        builder: (context, orient) {
          final landscape = orient == Orientation.landscape;
          final bg = landscape
              ? AppAssets.loadingHorizontal
              : AppAssets.loadingVertical;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(bg, fit: BoxFit.cover),
              Container(color: Colors.black.withValues(alpha: 0.15)),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: landscape ? 80 : 32,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Spacer(),
                      _LoadingText(animation: _dotsCtrl),
                      const SizedBox(height: 14),
                      _ProgressTrack(
                        value: _progress,
                        width: landscape ? 420 : 280,
                      ),
                      const SizedBox(height: 28),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Animated `Loading...` text — matches `LoadingScreen` so the two
/// screens feel like one continuous experience.
class _LoadingText extends StatelessWidget {
  const _LoadingText({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final dotCount = (animation.value * 4).floor() % 4;
        return Text(
          'Loading${'.' * dotCount}',
          style: AppTheme.title(22, color: Colors.white).copyWith(
            shadows: const [
              Shadow(
                color: Colors.black54,
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProgressTrack extends StatelessWidget {
  const _ProgressTrack({required this.value, required this.width});

  final double value;
  final double width;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return Container(
      width: width,
      height: 18,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24, width: 1.5),
      ),
      child: Stack(
        children: [
          AnimatedFractionallySizedBox(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
            alignment: Alignment.centerLeft,
            widthFactor: clamped,
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.green, AppColors.gold],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          Center(
            child: Text(
              '${(clamped * 100).round()}%',
              style: AppTheme.title(11, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
