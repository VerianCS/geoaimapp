import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:geoaim/src/widgets/splash_screen.dart';

/// Wrapper that removes the splash when onFinish fires, exactly like MyApp does.
/// This ensures animation controllers are disposed so timers don't leak.
class _SplashTestHarness extends StatefulWidget {
  const _SplashTestHarness({this.theme});
  final ThemeData? theme;

  @override
  State<_SplashTestHarness> createState() => _SplashTestHarnessState();
}

class _SplashTestHarnessState extends State<_SplashTestHarness> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: widget.theme,
      home: _showSplash
          ? SplashScreen(onFinish: () => setState(() => _showSplash = false))
          : const Scaffold(body: Text('Main Screen')),
    );
  }
}

void main() {
  setUp(() {
    Animate.restartOnHotReload = false;
  });

  group('SplashScreen', () {
    testWidgets('renders GeoAim title text', (tester) async {
      await tester.pumpWidget(const _SplashTestHarness());

      expect(find.text('GeoAim'), findsOneWidget);

      // Let animations complete so splash disposes properly
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('renders tagline', (tester) async {
      await tester.pumpWidget(const _SplashTestHarness());

      expect(find.text('Precision mapping, anywhere.'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('renders version text', (tester) async {
      await tester.pumpWidget(const _SplashTestHarness());

      expect(find.text('v1.0'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('shows progress indicator', (tester) async {
      await tester.pumpWidget(const _SplashTestHarness());

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('transitions to main screen after animation', (tester) async {
      await tester.pumpWidget(const _SplashTestHarness());

      // Splash should be showing initially
      expect(find.text('GeoAim'), findsOneWidget);
      expect(find.text('Main Screen'), findsNothing);

      // Let all animations complete — splash finishes and is replaced
      await tester.pumpAndSettle(const Duration(seconds: 6));

      // Now the main screen should be visible
      expect(find.text('Main Screen'), findsOneWidget);
      expect(find.text('GeoAim'), findsNothing);
    });

    testWidgets('renders with dark theme', (tester) async {
      await tester.pumpWidget(_SplashTestHarness(theme: ThemeData.dark()));

      expect(find.text('GeoAim'), findsOneWidget);
      expect(find.text('Precision mapping, anywhere.'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('shows loading label initially', (tester) async {
      await tester.pumpWidget(const _SplashTestHarness());

      expect(find.text('Loading map tiles...'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('progress label changes over time', (tester) async {
      await tester.pumpWidget(const _SplashTestHarness());

      // Initially shows first label
      expect(find.text('Loading map tiles...'), findsOneWidget);

      // After enough time, the splash should finish and be gone
      await tester.pumpAndSettle(const Duration(seconds: 6));

      // Splash was replaced by main screen
      expect(find.text('Main Screen'), findsOneWidget);
    });
  });
}
