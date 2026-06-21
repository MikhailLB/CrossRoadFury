import 'package:flutter/material.dart';

/// Cosmetic chicken skins. Since the project ships a single chicken
/// animation set, skins are color tints applied over the frames
/// (plus a special "golden" treatment).
class Skin {
  final String id;
  final String name;
  final int coinPrice;
  final int gemPrice;
  final Color tint;

  /// 0 = no tint, 1 = full tint.
  final double tintStrength;
  final bool golden;

  const Skin({
    required this.id,
    required this.name,
    this.coinPrice = 0,
    this.gemPrice = 0,
    this.tint = Colors.transparent,
    this.tintStrength = 0,
    this.golden = false,
  });

  bool get isFree => coinPrice == 0 && gemPrice == 0;
  bool get isPremium => gemPrice > 0;
}

class Skins {
  Skins._();

  static const Skin classic = Skin(id: 'classic', name: 'Classic');

  static const List<Skin> all = [
    classic,
    Skin(
      id: 'snow',
      name: 'Snow White',
      coinPrice: 3000,
      tint: Color(0xFFBFE9FF),
      tintStrength: 0.35,
    ),
    Skin(
      id: 'sunset',
      name: 'Sunset',
      coinPrice: 6000,
      tint: Color(0xFFFF8A4C),
      tintStrength: 0.45,
    ),
    Skin(
      id: 'toxic',
      name: 'Toxic',
      coinPrice: 12000,
      tint: Color(0xFF7CFF5A),
      tintStrength: 0.5,
    ),
    Skin(
      id: 'royal',
      name: 'Royal Purple',
      coinPrice: 20000,
      tint: Color(0xFFB46CFF),
      tintStrength: 0.5,
    ),
    Skin(
      id: 'shadow',
      name: 'Shadow',
      gemPrice: 25,
      tint: Color(0xFF3A3F4A),
      tintStrength: 0.6,
    ),
    Skin(
      id: 'golden',
      name: 'Golden Legend',
      gemPrice: 60,
      tint: Color(0xFFFFD24A),
      tintStrength: 0.55,
      golden: true,
    ),
  ];

  static Skin byId(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => classic);
}
