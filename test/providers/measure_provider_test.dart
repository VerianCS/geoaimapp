import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:geoaim/src/providers/measure_provider.dart';

void main() {
  group('MeasureState', () {
    test('initial state', () {
      final state = MeasureState();
      expect(state.points, isEmpty);
      expect(state.isActive, isFalse);
      expect(state.totalDistance, 0.0);
    });

    test('totalDistance with no points is zero', () {
      final state = MeasureState(points: const []);
      expect(state.totalDistance, 0.0);
    });

    test('totalDistance with one point is zero', () {
      final state = MeasureState(points: const [LatLng(37.0, -122.0)]);
      expect(state.totalDistance, 0.0);
    });

    test('totalDistance calculates for two points', () {
      final state = MeasureState(
        points: const [
          LatLng(37.7749, -122.4194),
          LatLng(37.7849, -122.4094),
        ],
      );
      // ~1.4 km apart — check it's > 0 and in a reasonable range
      expect(state.totalDistance, greaterThan(1000));
      expect(state.totalDistance, lessThan(2000));
    });

    test('totalDistance sums multiple segments', () {
      final state = MeasureState(
        points: const [
          LatLng(37.7749, -122.4194),
          LatLng(37.7849, -122.4094),
          LatLng(37.7949, -122.3994),
        ],
      );
      final distTwo = MeasureState(
        points: const [
          LatLng(37.7749, -122.4194),
          LatLng(37.7849, -122.4094),
        ],
      ).totalDistance;

      // Three points = 2 segments — total should be greater than single segment
      expect(state.totalDistance, greaterThan(distTwo));
    });

    test('copyWith preserves fields', () {
      final state = MeasureState(isActive: true, points: const [LatLng(0, 0)]);
      final copy = state.copyWith(isActive: false);
      expect(copy.isActive, isFalse);
      expect(copy.points.length, 1);
    });
  });

  group('MeasureNotifier', () {
    late MeasureNotifier notifier;

    setUp(() {
      notifier = MeasureNotifier();
    });

    test('toggleActive enables and clears points', () {
      notifier.toggleActive();
      expect(notifier.state.isActive, isTrue);
      expect(notifier.state.points, isEmpty);
    });

    test('toggleActive again disables', () {
      notifier.toggleActive();
      notifier.addPoint(const LatLng(0, 0));
      notifier.toggleActive();
      expect(notifier.state.isActive, isFalse);
      expect(notifier.state.points, isEmpty);
    });

    test('addPoint only works when active', () {
      // Not active — should not add
      notifier.addPoint(const LatLng(37.0, -122.0));
      expect(notifier.state.points, isEmpty);

      // Activate then add
      notifier.toggleActive();
      notifier.addPoint(const LatLng(37.0, -122.0));
      expect(notifier.state.points.length, 1);
    });

    test('addPoint accumulates points', () {
      notifier.toggleActive();
      notifier.addPoint(const LatLng(37.0, -122.0));
      notifier.addPoint(const LatLng(37.1, -122.1));
      notifier.addPoint(const LatLng(37.2, -122.2));
      expect(notifier.state.points.length, 3);
    });

    test('clear removes all points', () {
      notifier.toggleActive();
      notifier.addPoint(const LatLng(37.0, -122.0));
      notifier.addPoint(const LatLng(37.1, -122.1));
      notifier.clear();
      expect(notifier.state.points, isEmpty);
      // Still active after clear
      expect(notifier.state.isActive, isTrue);
    });
  });
}
