import 'package:flutter/material.dart';
import '../core/app_assets.dart';

/// Rooms / themes unlocked as the player levels up.
class GameRoom {
  final String id;
  final String name;
  final int unlockLevel;
  final String background;

  /// Tint blended over the road area to differentiate themes.
  final Color roadTint;

  const GameRoom({
    required this.id,
    required this.name,
    required this.unlockLevel,
    required this.background,
    this.roadTint = Colors.transparent,
  });
}

class Rooms {
  Rooms._();

  static const List<GameRoom> all = [
    GameRoom(
      id: 'classic',
      name: 'Classic Slot',
      unlockLevel: 1,
      background: AppAssets.bgStart,
    ),
    GameRoom(
      id: 'neon',
      name: 'Neon City',
      unlockLevel: 5,
      background: AppAssets.bgStart2,
      roadTint: Color(0x332E6BFF),
    ),
    GameRoom(
      id: 'highway',
      name: 'Night Highway',
      unlockLevel: 10,
      background: AppAssets.bgLines,
      roadTint: Color(0x33B400FF),
    ),
    GameRoom(
      id: 'vegas',
      name: 'Vegas Finale',
      unlockLevel: 20,
      background: AppAssets.bgEnd,
      roadTint: Color(0x33FF9500),
    ),
  ];

  static GameRoom byId(String id) =>
      all.firstWhere((r) => r.id == id, orElse: () => all.first);

  static List<GameRoom> unlockedFor(int level) =>
      all.where((r) => level >= r.unlockLevel).toList();
}
