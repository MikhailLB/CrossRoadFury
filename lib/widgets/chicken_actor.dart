import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/frame_cache.dart';
import '../data/skins.dart';
import 'sprite_sequence.dart';

enum ChickenMode { idle, jump, dead }

class ChickenActor extends StatelessWidget {
  const ChickenActor({
    super.key,
    required this.mode,
    required this.skin,
    this.onJumpComplete,
    this.jumpDurationMs = 520,
  });

  final ChickenMode mode;
  final Skin skin;
  final VoidCallback? onJumpComplete;
  final int jumpDurationMs;

  @override
  Widget build(BuildContext context) {
    final cache = FrameCache.instance;

    switch (mode) {
      case ChickenMode.idle:
        if (cache.idle.isEmpty) return _fallback();
        return SpriteSequence(
          key: const ValueKey('chicken-idle'),
          frames: cache.idle,
          fps: 20,
          loop: true,
          skin: skin,
        );
      case ChickenMode.jump:
        if (cache.jump.isEmpty) {
          onJumpComplete?.call();
          return _fallback();
        }
        final fps = cache.jump.length / (jumpDurationMs / 1000);
        return SpriteSequence(
          key: const ValueKey('chicken-jump'),
          frames: cache.jump,
          fps: fps,
          loop: false,
          skin: skin,
          onComplete: onJumpComplete,
        );
      case ChickenMode.dead:
        Widget dead = Image.asset(AppAssets.chickenDead, fit: BoxFit.contain);
        if (skin.tintStrength > 0) {
          dead = ColorFiltered(
            colorFilter: ColorFilter.mode(
              skin.tint.withValues(alpha: skin.tintStrength),
              BlendMode.srcATop,
            ),
            child: dead,
          );
        }
        return dead;
    }
  }

  Widget _fallback() =>
      Image.asset(AppAssets.chicken, fit: BoxFit.contain);
}
