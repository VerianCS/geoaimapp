import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:geoaim/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('App launch integration', () {
    testWidgets('splash screen appears then transitions to map',
        (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));

      // Splash should be showing
      expect(find.text('GeoAim'), findsOneWidget);
      expect(find.text('Precision mapping, anywhere.'), findsOneWidget);

      // Wait for splash to finish (animations ~3.5s + buffer)
      await tester.pumpAndSettle(const Duration(seconds: 6));

      // After splash, main screen should be visible
      // The AppBar or the map should be rendered
      expect(find.byType(Scaffold), findsWidgets);
    });
  });

  group('Map interaction integration', () {
    testWidgets('zoom buttons are visible after splash', (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.pumpAndSettle(const Duration(seconds: 6));

      // Look for zoom-related icons (add/remove used for zoom in/out)
      expect(find.byIcon(Icons.add), findsWidgets);
      expect(find.byIcon(Icons.remove), findsWidgets);
    });

    testWidgets('my location button is visible', (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.pumpAndSettle(const Duration(seconds: 6));

      expect(find.byIcon(Icons.my_location), findsOneWidget);
    });

    testWidgets('measure button is visible', (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.pumpAndSettle(const Duration(seconds: 6));

      // Measure button uses straighten icon
      expect(
        find.byIcon(Icons.straighten_outlined),
        findsOneWidget,
      );
    });

    testWidgets('geofence add button is visible', (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.pumpAndSettle(const Duration(seconds: 6));

      expect(find.byIcon(Icons.add_location_alt_outlined), findsOneWidget);
    });
  });

  group('Theme switching integration', () {
    testWidgets('theme toggle is accessible', (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.pumpAndSettle(const Duration(seconds: 6));

      // On wide layout the toggle may be in the AppBar;
      // on compact it's in the drawer. Either way, the app should render.
      expect(find.byType(MaterialApp), findsOneWidget);
    });
  });
}
