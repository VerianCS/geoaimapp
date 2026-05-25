import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geoaim/src/widgets/shimmer_loading.dart';

void main() {
  group('ShimmerLoading widgets', () {
    testWidgets('MapShimmerOverlay renders', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MapShimmerOverlay(),
          ),
        ),
      );

      expect(find.byType(MapShimmerOverlay), findsOneWidget);
    });

    testWidgets('AddressShimmer renders', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AddressShimmer(),
          ),
        ),
      );

      expect(find.byType(AddressShimmer), findsOneWidget);
    });

    testWidgets('LocationLoadingBanner renders', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LocationLoadingBanner(),
          ),
        ),
      );

      expect(find.byType(LocationLoadingBanner), findsOneWidget);
    });
  });
}
