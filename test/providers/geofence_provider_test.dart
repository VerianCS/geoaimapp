import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:geoaim/src/providers/geofence_provider.dart';

void main() {
  group('Geofence', () {
    test('contains returns true for point inside radius', () {
      final fence = Geofence(
        id: 'f1',
        label: 'Test',
        center: const LatLng(37.7749, -122.4194),
        radiusM: 500,
      );

      // Same point should be inside
      expect(fence.contains(const LatLng(37.7749, -122.4194)), isTrue);
      // Very close point
      expect(fence.contains(const LatLng(37.7751, -122.4190)), isTrue);
    });

    test('contains returns false for point outside radius', () {
      final fence = Geofence(
        id: 'f1',
        label: 'Test',
        center: const LatLng(37.7749, -122.4194),
        radiusM: 100,
      );

      // Far away point
      expect(fence.contains(const LatLng(38.0, -122.0)), isFalse);
    });

    test('copyWith preserves unmodified fields', () {
      const fence = Geofence(
        id: 'f1',
        label: 'Test',
        center: LatLng(37.0, -122.0),
        radiusM: 200,
        isInside: false,
        alertsEnabled: true,
      );

      final modified = fence.copyWith(radiusM: 500, isInside: true);
      expect(modified.id, 'f1');
      expect(modified.label, 'Test');
      expect(modified.radiusM, 500);
      expect(modified.isInside, isTrue);
      expect(modified.alertsEnabled, isTrue);
    });
  });

  group('GeofenceState', () {
    test('initial state', () {
      const state = GeofenceState();
      expect(state.fences, isEmpty);
      expect(state.lastEvent, isNull);
      expect(state.isAddingFence, isFalse);
    });

    test('copyWith clearEvent', () {
      final state = GeofenceState(
        lastEvent: GeofenceEvent(
          fence: const Geofence(
            id: 'x',
            label: 'x',
            center: LatLng(0, 0),
            radiusM: 100,
          ),
          entered: true,
          timestamp: DateTime.now(),
        ),
      );
      final cleared = state.copyWith(clearEvent: true);
      expect(cleared.lastEvent, isNull);
    });
  });

  group('GeofenceNotifier', () {
    late GeofenceNotifier notifier;

    setUp(() {
      notifier = GeofenceNotifier();
    });

    test('addFence creates a new fence and exits adding mode', () {
      notifier.toggleAddingMode();
      expect(notifier.state.isAddingFence, isTrue);

      notifier.addFence(const LatLng(37.7749, -122.4194), label: 'Home');

      expect(notifier.state.fences.length, 1);
      expect(notifier.state.fences.first.label, 'Home');
      expect(notifier.state.fences.first.radiusM, 200);
      expect(notifier.state.fences.first.center.latitude, closeTo(37.7749, 0.001));
      expect(notifier.state.isAddingFence, isFalse);
    });

    test('addFence uses default label', () {
      notifier.addFence(const LatLng(0, 0));
      expect(notifier.state.fences.first.label, contains('Fence'));
    });

    test('addFence uses custom radius', () {
      notifier.addFence(const LatLng(0, 0), radiusM: 500);
      expect(notifier.state.fences.first.radiusM, 500);
    });

    test('removeFence deletes by id', () {
      notifier.addFence(const LatLng(0, 0), label: 'First');
      notifier.addFence(const LatLng(1, 1), label: 'Second');
      expect(notifier.state.fences.length, 2);

      final idToRemove = notifier.state.fences.first.id;
      notifier.removeFence(idToRemove);

      expect(notifier.state.fences.length, 1);
      expect(notifier.state.fences.first.label, 'Second');
    });

    test('toggleAlerts flips alertsEnabled', () {
      notifier.addFence(const LatLng(0, 0));
      final id = notifier.state.fences.first.id;
      expect(notifier.state.fences.first.alertsEnabled, isTrue);

      notifier.toggleAlerts(id);
      expect(notifier.state.fences.first.alertsEnabled, isFalse);

      notifier.toggleAlerts(id);
      expect(notifier.state.fences.first.alertsEnabled, isTrue);
    });

    test('setRadius updates the radius', () {
      notifier.addFence(const LatLng(0, 0));
      final id = notifier.state.fences.first.id;

      notifier.setRadius(id, 1000);
      expect(notifier.state.fences.first.radiusM, 1000);
    });

    test('toggleAddingMode flips the flag', () {
      expect(notifier.state.isAddingFence, isFalse);
      notifier.toggleAddingMode();
      expect(notifier.state.isAddingFence, isTrue);
      notifier.toggleAddingMode();
      expect(notifier.state.isAddingFence, isFalse);
    });

    test('checkProximity detects entering a geofence', () {
      notifier.addFence(
        const LatLng(37.7749, -122.4194),
        label: 'Office',
        radiusM: 500,
      );

      // User is far away
      notifier.checkProximity(const LatLng(38.0, -121.0));
      expect(notifier.state.fences.first.isInside, isFalse);
      expect(notifier.state.lastEvent, isNull);

      // User moves inside
      notifier.checkProximity(const LatLng(37.7749, -122.4194));
      expect(notifier.state.fences.first.isInside, isTrue);
      expect(notifier.state.lastEvent, isNotNull);
      expect(notifier.state.lastEvent!.entered, isTrue);
      expect(notifier.state.lastEvent!.fence.label, 'Office');
    });

    test('checkProximity detects exiting a geofence', () {
      notifier.addFence(
        const LatLng(37.7749, -122.4194),
        label: 'Office',
        radiusM: 500,
      );

      // Enter first
      notifier.checkProximity(const LatLng(37.7749, -122.4194));
      expect(notifier.state.fences.first.isInside, isTrue);
      notifier.clearEvent();

      // Then exit
      notifier.checkProximity(const LatLng(38.0, -121.0));
      expect(notifier.state.fences.first.isInside, isFalse);
      expect(notifier.state.lastEvent, isNotNull);
      expect(notifier.state.lastEvent!.entered, isFalse);
    });

    test('checkProximity does not fire event when alerts disabled', () {
      notifier.addFence(const LatLng(37.7749, -122.4194), radiusM: 500);
      final id = notifier.state.fences.first.id;
      notifier.toggleAlerts(id); // disable alerts

      // Move inside
      notifier.checkProximity(const LatLng(37.7749, -122.4194));
      expect(notifier.state.fences.first.isInside, isTrue);
      // But no event because alerts are off
      expect(notifier.state.lastEvent, isNull);
    });

    test('clearEvent removes lastEvent', () {
      notifier.addFence(const LatLng(37.7749, -122.4194), radiusM: 500);
      notifier.checkProximity(const LatLng(37.7749, -122.4194));
      expect(notifier.state.lastEvent, isNotNull);

      notifier.clearEvent();
      expect(notifier.state.lastEvent, isNull);
    });

    test('handles multiple fences correctly', () {
      notifier.addFence(const LatLng(37.7749, -122.4194),
          label: 'A', radiusM: 100);
      notifier.addFence(const LatLng(40.7128, -74.0060),
          label: 'B', radiusM: 100);

      // User near fence A only
      notifier.checkProximity(const LatLng(37.7749, -122.4194));

      final fenceA = notifier.state.fences.firstWhere((f) => f.label == 'A');
      final fenceB = notifier.state.fences.firstWhere((f) => f.label == 'B');
      expect(fenceA.isInside, isTrue);
      expect(fenceB.isInside, isFalse);
    });
  });
}
