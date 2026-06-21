// PushInvitePage — interstitial that asks the user for the system
// notification permission before opening the partner WebView.
//
// Two backgrounds (portrait + landscape) come from the project's
// custom artwork; the buttons sit on top as `Positioned` widgets.
//
// Visual identity (intentionally different from the gold-pill template):
//   • ACCEPT  — green→gold flat capsule, soft drop-shadow, no glow
//                pulse. A small chevron sits on the right.
//   • SKIP    — outlined ghost button with frosted backdrop. A short
//                eye-strike line crosses out the icon when pressed.

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../env/facade.dart';
import '../runtime/link_probe.dart';
import '../runtime/push_relay.dart';
import '../runtime/store_box.dart';
import 'browser_shell_page.dart' deferred as browser;

class PushInvitePage extends StatefulWidget {
  const PushInvitePage({
    super.key,
    required this.store,
    required this.pushRelay,
    required this.linkProbe,
    required this.partnerUrl,
  });

  final StoreBox store;
  final PushRelay pushRelay;
  final LinkProbe linkProbe;
  final String partnerUrl;

  @override
  State<PushInvitePage> createState() => _PushInvitePageState();
}

class _PushInvitePageState extends State<PushInvitePage> {
  bool _navigating = false;

  Future<void> _onAccept() async {
    if (_navigating) return;
    final granted = await widget.pushRelay.requestPermission();
    if (!granted) {
      await _snooze();
    }
    await _proceed();
  }

  Future<void> _onSkip() async {
    if (_navigating) return;
    await _snooze();
    await _proceed();
  }

  Future<void> _snooze() async {
    final secondsFromNow =
        DateTime.now().millisecondsSinceEpoch ~/ 1000 +
            ProjectFacade.pushPromoCooldown.inSeconds;
    await widget.store.snoozePushPromo(secondsFromNow);
  }

  Future<void> _proceed() async {
    if (_navigating) return;
    _navigating = true;
    await browser.loadLibrary();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => browser.BrowserShellPage(
          url: widget.partnerUrl,
          store: widget.store,
          pushRelay: widget.pushRelay,
          linkProbe: widget.linkProbe,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final landscape = mq.orientation == Orientation.landscape;
    final bgPath = landscape
        ? 'assets/notify/landscape.webp'
        : 'assets/notify/portrait.webp';

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Project-specific background artwork.
          Image.asset(bgPath, fit: BoxFit.cover, gaplessPlayback: true),

          // Buttons sit immediately below the marble "ALLOW
          // NOTIFICATIONS" panel of the artwork — both in portrait
          // and landscape — so the call to action is visually paired
          // with the headline text.
          if (!landscape)
            Positioned(
              left: size.width * 0.12,
              right: size.width * 0.12,
              top: size.height * 0.60,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AcceptCapsule(onTap: _onAccept),
                  const SizedBox(height: 14),
                  _SkipGhost(onTap: _onSkip),
                ],
              ),
            )
          else
            Positioned(
              left: 0,
              right: 0,
              top: size.height * 0.78,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: size.width * 0.36,
                    child: _AcceptCapsule(onTap: _onAccept, compact: true),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: size.width * 0.28,
                    child: _SkipGhost(onTap: _onSkip, compact: true),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ── ACCEPT — flat green→gold capsule with a chevron and shadow ─────

class _AcceptCapsule extends StatefulWidget {
  const _AcceptCapsule({required this.onTap, this.compact = false});

  final VoidCallback onTap;
  final bool compact;

  @override
  State<_AcceptCapsule> createState() => _AcceptCapsuleState();
}

class _AcceptCapsuleState extends State<_AcceptCapsule> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final h = widget.compact ? 46.0 : 58.0;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        height: h,
        transform: _down
            ? (Matrix4.identity()..scaleByDouble(0.97, 0.97, 0.97, 1.0))
            : Matrix4.identity(),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _down
                ? const [Color(0xFF2E9E45), Color(0xFFD89400)]
                : const [AppColors.green, AppColors.gold],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(h / 2),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.18),
            width: 1.4,
          ),
          boxShadow: _down
              ? const []
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.42),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: AppColors.green.withValues(alpha: 0.30),
                    blurRadius: 22,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              'Accept',
              style: AppTheme.title(
                widget.compact ? 16 : 19,
                color: Colors.white,
              ).copyWith(
                letterSpacing: 0.4,
                shadows: const [
                  Shadow(
                    color: Color(0x66000000),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 18,
              child: Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.85),
                size: widget.compact ? 22 : 26,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── SKIP — frosted ghost capsule with an outline ───────────────────

class _SkipGhost extends StatefulWidget {
  const _SkipGhost({required this.onTap, this.compact = false});

  final VoidCallback onTap;
  final bool compact;

  @override
  State<_SkipGhost> createState() => _SkipGhostState();
}

class _SkipGhostState extends State<_SkipGhost> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final h = widget.compact ? 38.0 : 46.0;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 100),
        opacity: _down ? 0.55 : 1.0,
        child: Container(
          height: h,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.32),
            borderRadius: BorderRadius.circular(h / 2),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.notifications_off_outlined,
                  size: widget.compact ? 16 : 18,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 8),
                Text(
                  'Skip',
                  style: AppTheme.title(
                    widget.compact ? 14 : 16,
                    color: Colors.white,
                  ).copyWith(letterSpacing: 0.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
