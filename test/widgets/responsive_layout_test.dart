import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geoaim/src/widgets/responsive_layout.dart';

void main() {
  group('ResponsiveLayout', () {
    Widget buildWithWidth(double width, Widget child) {
      return MediaQuery(
        data: MediaQueryData(size: Size(width, 800)),
        child: child,
      );
    }

    testWidgets('compact for narrow screens', (tester) async {
      late LayoutSize result;
      await tester.pumpWidget(
        buildWithWidth(
          500,
          Builder(builder: (context) {
            result = ResponsiveLayout.of(context);
            return const SizedBox();
          }),
        ),
      );
      expect(result, LayoutSize.compact);
    });

    testWidgets('medium for mid-width screens', (tester) async {
      late LayoutSize result;
      await tester.pumpWidget(
        buildWithWidth(
          700,
          Builder(builder: (context) {
            result = ResponsiveLayout.of(context);
            return const SizedBox();
          }),
        ),
      );
      expect(result, LayoutSize.medium);
    });

    testWidgets('expanded for wide screens', (tester) async {
      late LayoutSize result;
      await tester.pumpWidget(
        buildWithWidth(
          1200,
          Builder(builder: (context) {
            result = ResponsiveLayout.of(context);
            return const SizedBox();
          }),
        ),
      );
      expect(result, LayoutSize.expanded);
    });

    testWidgets('showSidePanel true only for expanded', (tester) async {
      late bool compact, medium, expanded;
      await tester.pumpWidget(
        buildWithWidth(500, Builder(builder: (context) {
          compact = ResponsiveLayout.showSidePanel(context);
          return const SizedBox();
        })),
      );
      await tester.pumpWidget(
        buildWithWidth(700, Builder(builder: (context) {
          medium = ResponsiveLayout.showSidePanel(context);
          return const SizedBox();
        })),
      );
      await tester.pumpWidget(
        buildWithWidth(1200, Builder(builder: (context) {
          expanded = ResponsiveLayout.showSidePanel(context);
          return const SizedBox();
        })),
      );
      expect(compact, isFalse);
      expect(medium, isFalse);
      expect(expanded, isTrue);
    });

    testWidgets('searchBarMaxWidth varies by layout', (tester) async {
      late double compactWidth, expandedWidth;
      await tester.pumpWidget(
        buildWithWidth(400, Builder(builder: (context) {
          compactWidth = ResponsiveLayout.searchBarMaxWidth(context);
          return const SizedBox();
        })),
      );
      await tester.pumpWidget(
        buildWithWidth(1200, Builder(builder: (context) {
          expandedWidth = ResponsiveLayout.searchBarMaxWidth(context);
          return const SizedBox();
        })),
      );
      expect(compactWidth, double.infinity);
      expect(expandedWidth, 520);
    });

    testWidgets('controlButtonsBottom accounts for bottom sheet', (tester) async {
      late double withSheet, withoutSheet;
      await tester.pumpWidget(
        buildWithWidth(400, Builder(builder: (context) {
          withSheet = ResponsiveLayout.controlButtonsBottom(
            context, hasBottomSheet: true,
          );
          withoutSheet = ResponsiveLayout.controlButtonsBottom(
            context, hasBottomSheet: false,
          );
          return const SizedBox();
        })),
      );
      expect(withSheet, greaterThan(withoutSheet));
    });

    testWidgets('sidePanelWidth varies by screen width', (tester) async {
      late double narrow, wide;
      await tester.pumpWidget(
        buildWithWidth(900, Builder(builder: (context) {
          narrow = ResponsiveLayout.sidePanelWidth(context);
          return const SizedBox();
        })),
      );
      await tester.pumpWidget(
        buildWithWidth(1400, Builder(builder: (context) {
          wide = ResponsiveLayout.sidePanelWidth(context);
          return const SizedBox();
        })),
      );
      expect(narrow, 340);
      expect(wide, 380);
    });
  });
}
