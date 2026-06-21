import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../data/skins.dart';

/// Plays a list of pre-decoded [ui.Image] frames as a flip-book animation
/// using a single repainting CustomPaint (cheap, no per-frame decoding).
class SpriteSequence extends StatefulWidget {
  const SpriteSequence({
    super.key,
    required this.frames,
    required this.fps,
    this.loop = true,
    this.onComplete,
    this.skin,
  });

  final List<ui.Image> frames;
  final double fps;
  final bool loop;
  final VoidCallback? onComplete;
  final Skin? skin;

  @override
  State<SpriteSequence> createState() => _SpriteSequenceState();
}

class _SpriteSequenceState extends State<SpriteSequence>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    final durationMs = widget.frames.isEmpty
        ? 16
        : (widget.frames.length / widget.fps * 1000).round();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: durationMs),
    );
    _controller.addStatusListener((s) {
      if (s == AnimationStatus.completed && !widget.loop && !_completed) {
        _completed = true;
        widget.onComplete?.call();
      }
    });
    if (widget.loop) {
      _controller.repeat();
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.frames.isEmpty) return const SizedBox.shrink();
    return RepaintBoundary(
      child: CustomPaint(
        painter: _SpritePainter(
          frames: widget.frames,
          progress: _controller,
          loop: widget.loop,
          tint: widget.skin?.tint,
          tintStrength: widget.skin?.tintStrength ?? 0,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _SpritePainter extends CustomPainter {
  _SpritePainter({
    required this.frames,
    required this.progress,
    required this.loop,
    required this.tint,
    required this.tintStrength,
  }) : super(repaint: progress);

  final List<ui.Image> frames;
  final Animation<double> progress;
  final bool loop;
  final Color? tint;
  final double tintStrength;

  @override
  void paint(Canvas canvas, Size size) {
    final count = frames.length;
    int index = (progress.value * count).floor();
    if (index >= count) index = count - 1;
    if (index < 0) index = 0;
    final img = frames[index];

    final imgW = img.width.toDouble();
    final imgH = img.height.toDouble();
    final scale =
        (size.width / imgW).clamp(0.0, size.height / imgH);
    final dstW = imgW * scale;
    final dstH = imgH * scale;
    final dst = Rect.fromLTWH(
      (size.width - dstW) / 2,
      (size.height - dstH) / 2,
      dstW,
      dstH,
    );
    final src = Rect.fromLTWH(0, 0, imgW, imgH);

    final paint = Paint()..filterQuality = FilterQuality.low;

    if (tint != null && tintStrength > 0) {
      canvas.saveLayer(dst, Paint());
      canvas.drawImageRect(img, src, dst, paint);
      canvas.drawRect(
        dst,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..color = tint!.withValues(alpha: tintStrength),
      );
      canvas.restore();
    } else {
      canvas.drawImageRect(img, src, dst, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpritePainter oldDelegate) =>
      oldDelegate.frames != frames;
}
