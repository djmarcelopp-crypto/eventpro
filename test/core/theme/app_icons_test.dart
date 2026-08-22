import 'package:eventpro/core/theme/app_colors.dart';
import 'package:eventpro/core/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppIcon', () {
    testWidgets('renders every glyph at 24 without exceptions',
        (tester) async {
      for (final glyph in AppIconGlyph.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: AppIcon(glyph, size: 24, color: AppColors.white),
              ),
            ),
          ),
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'glyph $glyph should paint without throwing',
        );
      }
    });

    testWidgets('scales across small, regular and large sizes',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                AppIcon(AppIconGlyph.contracts, size: 14),
                AppIcon(AppIconGlyph.contracts, size: 24),
                AppIcon(AppIconGlyph.contracts, size: 48),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('repaints when glyph or color changes', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppIcon(AppIconGlyph.contracts, color: AppColors.white),
          ),
        ),
      );
      final first = _painterOf(tester);

      // Same config: no repaint needed.
      expect(first.shouldRepaint(first), isFalse);

      // Different glyph: repaint needed.
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppIcon(AppIconGlyph.library, color: AppColors.white),
          ),
        ),
      );
      final second = _painterOf(tester);
      expect(second.shouldRepaint(first), isTrue);

      // Different color: repaint needed.
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppIcon(
              AppIconGlyph.library,
              color: AppColors.primary,
            ),
          ),
        ),
      );
      final third = _painterOf(tester);
      expect(third.shouldRepaint(second), isTrue);
    });
  });
}

CustomPainter _painterOf(WidgetTester tester) {
  final icon = find.byType(AppIcon);
  final customPaint = tester.widget<CustomPaint>(
    find.descendant(of: icon, matching: find.byType(CustomPaint)).first,
  );
  return customPaint.painter!;
}
