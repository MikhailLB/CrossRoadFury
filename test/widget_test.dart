import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:crossroad_fury/core/theme.dart';
import 'package:crossroad_fury/data/difficulty.dart';

void main() {
  test('medium difficulty multipliers match expected progression', () {
    final cfg = DifficultyConfig.of(Difficulty.medium);
    expect((cfg.multiplierForStep(1) * 100).round(), 108);
    expect(cfg.multiplierForStep(2) > cfg.multiplierForStep(1), isTrue);
  });

  testWidgets('theme builds', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const SizedBox.shrink()),
    );
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
