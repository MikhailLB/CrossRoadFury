// OfflineNoticePage — shown when the gray flow loses connectivity.
//
// Background uses the project's custom no-wifi artwork (portrait /
// landscape variants). The Retry button rebuilds the previous page
// via the supplied `rebuilder` callback so the boot gate or
// browser shell page can resume from where it left off.

import 'package:flutter/material.dart';

import '../../core/theme.dart';

class OfflineNoticePage extends StatefulWidget {
  const OfflineNoticePage({super.key, required this.rebuilder});

  final WidgetBuilder rebuilder;

  @override
  State<OfflineNoticePage> createState() => _OfflineNoticePageState();
}

class _OfflineNoticePageState extends State<OfflineNoticePage> {
  bool _retrying = false;

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    await Future.delayed(const Duration(milliseconds: 750));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: widget.rebuilder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final landscape = mq.orientation == Orientation.landscape;
    final bg = landscape
        ? 'assets/offline/landscape.webp'
        : 'assets/offline/portrait.webp';

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(bg, fit: BoxFit.cover, gaplessPlayback: true),

          // Retry button — anchored to the bottom of the screen, with
          // a comfortable margin so it sits below the wooden sign on
          // both orientations. Bottom-anchoring keeps the CTA in the
          // expected place across foldable / tall-aspect screens.
          if (!landscape)
            Positioned(
              left: size.width * 0.14,
              right: size.width * 0.14,
              bottom: size.height * 0.13,
              child: _RetryPill(onTap: _retry, busy: _retrying),
            )
          else
            Positioned(
              left: 0,
              right: 0,
              bottom: size.height * 0.10,
              child: Center(
                child: SizedBox(
                  width: size.width * 0.36,
                  child: _RetryPill(
                    onTap: _retry,
                    busy: _retrying,
                    compact: true,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RetryPill extends StatefulWidget {
  const _RetryPill({
    required this.onTap,
    required this.busy,
    this.compact = false,
  });

  final VoidCallback onTap;
  final bool busy;
  final bool compact;

  @override
  State<_RetryPill> createState() => _RetryPillState();
}

class _RetryPillState extends State<_RetryPill> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final h = widget.compact ? 46.0 : 56.0;
    return GestureDetector(
      onTapDown: widget.busy ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: widget.busy
          ? null
          : (_) {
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
          gradient: widget.busy
              ? null
              : LinearGradient(
                  colors: _down
                      ? const [Color(0xFF2E9E45), Color(0xFFD89400)]
                      : const [AppColors.green, AppColors.gold],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
          color: widget.busy
              ? Colors.black.withValues(alpha: 0.45)
              : null,
          borderRadius: BorderRadius.circular(h / 2),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1.3,
          ),
          boxShadow: widget.busy || _down
              ? const []
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 18,
                    offset: const Offset(0, 7),
                  ),
                ],
        ),
        child: Center(
          child: widget.busy
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Reconnecting',
                      style: AppTheme.title(
                        widget.compact ? 14 : 16,
                        color: Colors.white,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: widget.compact ? 19 : 22,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Retry',
                      style: AppTheme.title(
                        widget.compact ? 16 : 18,
                        color: Colors.white,
                      ).copyWith(letterSpacing: 0.6),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
