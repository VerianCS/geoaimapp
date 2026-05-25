import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geoaim/src/widgets/theme_toggle_switch.dart';

void main() {
  group('ThemeToggleSwitch', () {
    testWidgets('renders without error in light mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ThemeToggleSwitch(
              isDarkMode: false,
              onToggle: () {},
            ),
          ),
        ),
      );

      // The widget should be in the tree
      expect(find.byType(ThemeToggleSwitch), findsOneWidget);
    });

    testWidgets('renders without error in dark mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: ThemeToggleSwitch(
              isDarkMode: true,
              onToggle: () {},
            ),
          ),
        ),
      );

      expect(find.byType(ThemeToggleSwitch), findsOneWidget);
    });

    testWidgets('calls onToggle on tap', (tester) async {
      int toggleCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ThemeToggleSwitch(
              isDarkMode: false,
              onToggle: () => toggleCount++,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(ThemeToggleSwitch));
      expect(toggleCount, 1);

      await tester.tap(find.byType(ThemeToggleSwitch));
      expect(toggleCount, 2);
    });

    testWidgets('animates on mode change', (tester) async {
      bool isDark = false;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: ThemeToggleSwitch(
                  isDarkMode: isDark,
                  onToggle: () => setState(() => isDark = !isDark),
                ),
              );
            },
          ),
        ),
      );

      // Tap to switch to dark
      await tester.tap(find.byType(ThemeToggleSwitch));
      // Pump a few frames to let animation progress
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      // Should still be rendering (animation in progress)
      expect(find.byType(ThemeToggleSwitch), findsOneWidget);
      // Let animation finish completely
      await tester.pumpAndSettle();
      expect(find.byType(ThemeToggleSwitch), findsOneWidget);
    });
  });
}
