import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:geoaim/src/services/routing_service.dart';
import 'package:geoaim/src/providers/route_provider.dart';

/// A fake RoutingService for testing without network calls.
class FakeRoutingService extends RoutingService {
  RouteResult? resultToReturn;
  bool shouldThrow = false;
  int callCount = 0;

  FakeRoutingService() : super(baseUrl: 'https://fake');

  @override
  Future<RouteResult?> getRoute(
    LatLng origin,
    LatLng destination, {
    List<LatLng>? waypoints,
    String profile = 'driving',
  }) async {
    callCount++;
    if (shouldThrow) throw Exception('Network failure');
    return resultToReturn;
  }
}

void main() {
  late FakeRoutingService fakeService;
  late RouteNotifier notifier;

  final origin = const LatLng(37.7749, -122.4194);
  final destination = const LatLng(37.7850, -122.4000);

  final fakeRoute = RouteResult(
    geometry: [origin, destination],
    distanceM: 5000,
    durationS: 600,
    steps: const [],
    summary: 'Test Route',
  );

  setUp(() {
    fakeService = FakeRoutingService();
    notifier = RouteNotifier(fakeService);
  });

  group('RouteState', () {
    test('initial state is empty', () {
      expect(notifier.state.origin, isNull);
      expect(notifier.state.destination, isNull);
      expect(notifier.state.route, isNull);
      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, isNull);
      expect(notifier.state.hasRoute, isFalse);
      expect(notifier.state.activeStepIndex, 0);
    });

    test('copyWith preserves values', () {
      const s = RouteState(isLoading: true, activeStepIndex: 2);
      final s2 = s.copyWith(error: 'oops');
      expect(s2.isLoading, isTrue);
      expect(s2.activeStepIndex, 2);
      expect(s2.error, 'oops');
    });

    test('copyWith clearError removes error', () {
      const s = RouteState(error: 'err');
      final s2 = s.copyWith(clearError: true);
      expect(s2.error, isNull);
    });

    test('copyWith clearRoute removes route', () {
      final s = RouteState(route: fakeRoute);
      final s2 = s.copyWith(clearRoute: true);
      expect(s2.route, isNull);
    });
  });

  group('RouteNotifier', () {
    test('calculateRoute sets loading then success state', () async {
      fakeService.resultToReturn = fakeRoute;

      final states = <RouteState>[];
      notifier.addListener(states.add);

      await notifier.calculateRoute(origin, destination);

      // Should have captured: loading state, then result state
      expect(states.any((s) => s.isLoading), isTrue);
      expect(states.last.route, fakeRoute);
      expect(states.last.isLoading, isFalse);
      expect(states.last.error, isNull);
      expect(states.last.origin, origin);
      expect(states.last.destination, destination);
    });

    test('calculateRoute sets error when service returns null', () async {
      fakeService.resultToReturn = null;

      await notifier.calculateRoute(origin, destination);

      expect(notifier.state.route, isNull);
      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, isNotNull);
      expect(notifier.state.error, contains('Could not find'));
    });

    test('calculateRoute sets error on exception', () async {
      fakeService.shouldThrow = true;

      await notifier.calculateRoute(origin, destination);

      expect(notifier.state.route, isNull);
      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, contains('Routing failed'));
    });

    test('clearRoute resets to initial state', () async {
      fakeService.resultToReturn = fakeRoute;
      await notifier.calculateRoute(origin, destination);
      expect(notifier.state.hasRoute, isTrue);

      notifier.clearRoute();
      expect(notifier.state.origin, isNull);
      expect(notifier.state.destination, isNull);
      expect(notifier.state.route, isNull);
      expect(notifier.state.hasRoute, isFalse);
    });

    test('recalculateFrom uses new origin', () async {
      fakeService.resultToReturn = fakeRoute;
      await notifier.calculateRoute(origin, destination);

      final newOrigin = const LatLng(37.8, -122.5);
      await notifier.recalculateFrom(newOrigin);

      expect(fakeService.callCount, 2);
      expect(notifier.state.origin, newOrigin);
    });

    test('recalculateFrom does nothing without destination', () async {
      final newOrigin = const LatLng(37.8, -122.5);
      await notifier.recalculateFrom(newOrigin);
      expect(fakeService.callCount, 0);
    });

    test('setActiveStep clamps to valid range', () async {
      final routeWithSteps = RouteResult(
        geometry: [],
        distanceM: 1000,
        durationS: 120,
        steps: List.generate(
          5,
          (i) => RouteStep(
            instruction: 'Step $i',
            distanceM: 100,
            durationS: 20,
            maneuverType: 'turn',
            maneuverModifier: 'left',
            maneuverLocation: const LatLng(0, 0),
            name: '',
          ),
        ),
        summary: 'Test',
      );

      fakeService.resultToReturn = routeWithSteps;
      await notifier.calculateRoute(origin, destination);

      notifier.setActiveStep(3);
      expect(notifier.state.activeStepIndex, 3);

      notifier.setActiveStep(-1);
      expect(notifier.state.activeStepIndex, 0);

      notifier.setActiveStep(100);
      expect(notifier.state.activeStepIndex, 4);
    });

    test('setActiveStep does nothing without route', () {
      notifier.setActiveStep(2);
      expect(notifier.state.activeStepIndex, 0);
    });
  });
}
