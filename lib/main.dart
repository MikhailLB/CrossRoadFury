// Entry point. The shell decides which experience the user gets:
//   - `BrowserShellPage` for paid / non-organic installs
//   - the bundled chicken-road game for everyone else
//
// All real work lives in `lib/shell/boot.dart`; keeping `main.dart`
// this thin makes the transitions between projects cleaner and gives
// us one obvious place to swap entry points during testing.

import 'package:flutter/services.dart';

import 'shell/boot.dart' as shell;

void main() {
  shell.bootstrap();
}

/// Re-locks orientation to landscape. Imported from the loading
/// screen — kept in `main.dart` for backwards compatibility with the
/// existing game source tree.
Future<void> lockLandscape() async {
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
}
