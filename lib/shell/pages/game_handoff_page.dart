// GameHandoffPage — bridge between the gray-flow shell and the
// existing white-flow game.
//
// On first paint we:
//   • Set up the GameController via Provider so the rest of the game
//     tree (HomeScreen, GameScreen, dialogs) can `context.watch` it.
//   • Wire AudioService and HapticsService against the controller so
//     toggles in Settings still work.
//   • Start background music (the gray flow keeps audio silent).
//   • Lock landscape — the game itself is landscape-only.
//
// The actual loading screen UI is `LoadingScreen` (untouched), which
// pre-caches the chicken animation frames before navigating to the
// HomeScreen. The shell does not own that flow — we simply hand it
// off and let it run.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/audio_service.dart';
import '../../core/haptics_service.dart';
import '../../data/storage_repository.dart';
import '../../screens/loading_screen.dart';
import '../../state/game_controller.dart';

class GameHandoffPage extends StatefulWidget {
  const GameHandoffPage({super.key});

  @override
  State<GameHandoffPage> createState() => _GameHandoffPageState();
}

class _GameHandoffPageState extends State<GameHandoffPage> {
  Future<StorageRepository?>? _repoFuture;

  @override
  void initState() {
    super.initState();
    _repoFuture = _prepare();
  }

  Future<StorageRepository?> _prepare() async {
    // The shell wakes up before the game so we may already have
    // initialised these singletons; re-running them is safe.
    try {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

      final repo = await StorageRepository.create();
      try {
        await AudioService.instance.init();
      } catch (_) {
        // Audio failures should never block the game on a Play
        // moderator device — fall through with audio disabled.
      }
      return repo;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StorageRepository?>(
      future: _repoFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Colors.black,
            body: SizedBox.expand(),
          );
        }
        final repo = snap.data;
        if (repo == null) {
          // Last-ditch: the storage layer is broken. Render a fallback
          // screen instead of a black void so the user (or moderator)
          // gets a visible, non-crash exit point.
          return _StorageFailureFallback();
        }
        return ChangeNotifierProvider<GameController>(
          create: (_) {
            final game = GameController(repo);
            AudioService.instance.bindSettings(
              soundEnabled: () => game.soundEnabled,
              musicEnabled: () => game.musicEnabled,
            );
            HapticsService.instance.bindSettings(
              enabled: () => game.vibrationEnabled,
            );
            AudioService.instance.startMusic();
            return game;
          },
          child: const LoadingScreen(),
        );
      },
    );
  }
}

class _StorageFailureFallback extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 36),
          child: Text(
            'Storage is unavailable.\nPlease relaunch the app.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
        ),
      ),
    );
  }
}
