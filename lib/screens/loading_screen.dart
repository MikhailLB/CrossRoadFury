import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/frame_cache.dart';
import '../core/theme.dart';
import '../main.dart';
import 'home_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  double _progress = 0;
  bool _started = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _preload();
    }
  }

  Future<void> _preload() async {
    final start = DateTime.now();
    final statics = AppAssets.staticImages;
    // Decode animation frames once into ui.Image (first 70% of the bar).
    await FrameCache.instance.load(onProgress: (p) {
      if (mounted) setState(() => _progress = p * 0.7);
    });
    // Precache static images (last 30%).
    for (var i = 0; i < statics.length; i++) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(statics[i]), context);
      } catch (_) {
        // ignore individual asset failures
      }
      if (!mounted) return;
      setState(() => _progress = 0.7 + 0.3 * ((i + 1) / statics.length));
    }
    // keep the splash on screen for a minimum duration
    final elapsed = DateTime.now().difference(start).inMilliseconds;
    if (elapsed < 1600) {
      await Future.delayed(Duration(milliseconds: 1600 - elapsed));
    }
    if (!mounted) return;
    await lockLandscape();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isLandscape = orientation == Orientation.landscape;
          final bg = isLandscape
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
                    horizontal: isLandscape ? 80 : 32,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Spacer(),
                      _LoadingText(animation: _dots),
                      const SizedBox(height: 14),
                      _ProgressBar(
                        progress: _progress,
                        width: isLandscape ? 420 : 280,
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

class _LoadingText extends StatelessWidget {
  const _LoadingText({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final dotCount = (animation.value * 4).floor() % 4;
        final dots = '.' * dotCount;
        return Text(
          'Loading$dots',
          style: AppTheme.title(
            22,
            color: Colors.white,
          ).copyWith(
            shadows: const [
              Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
        );
      },
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.progress, required this.width});

  final double progress;
  final double width;

  @override
  Widget build(BuildContext context) {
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
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: progress.clamp(0.0, 1.0),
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
              '${(progress * 100).round()}%',
              style: AppTheme.title(11, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
