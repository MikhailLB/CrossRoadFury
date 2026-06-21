import 'dart:ui' as ui;
import 'package:flutter/services.dart';

import 'app_assets.dart';

/// Decodes the chicken animation frames once into [ui.Image] objects so the
/// game can swap pre-decoded frames cheaply (no per-frame asset decoding).
///
/// Frames are subsampled and downscaled to keep memory and draw cost low.
class FrameCache {
  FrameCache._();
  static final FrameCache instance = FrameCache._();

  final List<ui.Image> idle = [];
  final List<ui.Image> jump = [];
  bool _loaded = false;

  bool get isLoaded => _loaded;

  // Keep every Nth frame to lighten the animation.
  static const int _idleStride = 3; // 97 -> ~33 frames
  static const int _jumpStride = 2; // 49 -> ~25 frames
  static const int _decodeWidth = 240;

  Future<void> load({void Function(double progress)? onProgress}) async {
    if (_loaded) {
      onProgress?.call(1);
      return;
    }
    final idleSrc = _subsample(AppAssets.stayFrames, _idleStride);
    final jumpSrc = _subsample(AppAssets.jumpFrames, _jumpStride);
    final total = idleSrc.length + jumpSrc.length;
    var done = 0;

    for (final path in idleSrc) {
      idle.add(await _decode(path));
      done++;
      onProgress?.call(done / total);
    }
    for (final path in jumpSrc) {
      jump.add(await _decode(path));
      done++;
      onProgress?.call(done / total);
    }
    _loaded = true;
  }

  List<String> _subsample(List<String> src, int stride) {
    final out = <String>[];
    for (var i = 0; i < src.length; i += stride) {
      out.add(src[i]);
    }
    // always include the last frame for a clean loop/landing
    if (out.last != src.last) out.add(src.last);
    return out;
  }

  Future<ui.Image> _decode(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: _decodeWidth,
    );
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
