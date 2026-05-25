import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'location_provider.dart';

/// A geofence region defined by a center point and a radius.
class Geofence {
  final String id;
  final String label;
  final LatLng center;

  /// Radius in metres.
  final double radiusM;

  /// Whether the user is currently inside this fence.
  final bool isInside;

  /// Whether alerts are enabled for enter/exit events.
  final bool alertsEnabled;

  const Geofence({
    required this.id,
    required this.label,
    required this.center,
    required this.radiusM,
    this.isInside = false,
    this.alertsEnabled = true,
  });

  Geofence copyWith({
    String? label,
    LatLng? center,
    double? radiusM,
    bool? isInside,
    bool? alertsEnabled,
  }) {
    return Geofence(
      id: id,
      label: label ?? this.label,
      center: center ?? this.center,
      radiusM: radiusM ?? this.radiusM,
      isInside: isInside ?? this.isInside,
      alertsEnabled: alertsEnabled ?? this.alertsEnabled,
    );
  }

  /// Check whether [point] falls inside this fence.
  bool contains(LatLng point) {
    const dist = Distance();
    return dist.as(LengthUnit.Meter, center, point) <= radiusM;
  }
}

/// Event emitted when the user enters or exits a geofence.
class GeofenceEvent {
  final Geofence fence;
  final bool entered; // true = entered, false = exited
  final DateTime timestamp;

  const GeofenceEvent({
    required this.fence,
    required this.entered,
    required this.timestamp,
  });
}

class GeofenceState {
  final List<Geofence> fences;

  /// Most recent event (for snackbar / toast display).
  final GeofenceEvent? lastEvent;

  /// Whether geofence-adding mode is active (next map tap adds a fence).
  final bool isAddingFence;

  const GeofenceState({
    this.fences = const [],
    this.lastEvent,
    this.isAddingFence = false,
  });

  GeofenceState copyWith({
    List<Geofence>? fences,
    GeofenceEvent? lastEvent,
    bool clearEvent = false,
    bool? isAddingFence,
  }) {
    return GeofenceState(
      fences: fences ?? this.fences,
      lastEvent: clearEvent ? null : (lastEvent ?? this.lastEvent),
      isAddingFence: isAddingFence ?? this.isAddingFence,
    );
  }
}

class GeofenceNotifier extends StateNotifier<GeofenceState> {
  GeofenceNotifier() : super(const GeofenceState());

  int _nextId = 1;

  /// Add a new fence at [center] with optional [label] and [radiusM].
  void addFence(
    LatLng center, {
    String? label,
    double radiusM = 200,
  }) {
    final fence = Geofence(
      id: 'gf_${_nextId++}',
      label: label ?? 'Fence $_nextId',
      center: center,
      radiusM: radiusM,
    );
    state = state.copyWith(
      fences: [...state.fences, fence],
      isAddingFence: false,
    );
  }

  /// Remove fence by id.
  void removeFence(String id) {
    state = state.copyWith(
      fences: state.fences.where((f) => f.id != id).toList(),
    );
  }

  /// Toggle alerts for a specific fence.
  void toggleAlerts(String id) {
    state = state.copyWith(
      fences: state.fences.map((f) {
        if (f.id == id) return f.copyWith(alertsEnabled: !f.alertsEnabled);
        return f;
      }).toList(),
    );
  }

  /// Update the radius for a specific fence.
  void setRadius(String id, double radiusM) {
    state = state.copyWith(
      fences: state.fences.map((f) {
        if (f.id == id) return f.copyWith(radiusM: radiusM);
        return f;
      }).toList(),
    );
  }

  /// Toggle "adding fence" mode.
  void toggleAddingMode() {
    state = state.copyWith(isAddingFence: !state.isAddingFence);
  }

  /// Called when the user's location changes — checks enter/exit for all fences.
  void checkProximity(LatLng userLocation) {
    final updated = <Geofence>[];
    GeofenceEvent? event;

    for (final fence in state.fences) {
      final inside = fence.contains(userLocation);
      if (inside != fence.isInside) {
        // State changed
        final updatedFence = fence.copyWith(isInside: inside);
        updated.add(updatedFence);
        if (fence.alertsEnabled) {
          event = GeofenceEvent(
            fence: updatedFence,
            entered: inside,
            timestamp: DateTime.now(),
          );
        }
      } else {
        updated.add(fence);
      }
    }

    state = state.copyWith(
      fences: updated,
      lastEvent: event,
    );
  }

  /// Clear the last event after it's been shown.
  void clearEvent() {
    state = state.copyWith(clearEvent: true);
  }
}

final geofenceProvider =
    StateNotifierProvider<GeofenceNotifier, GeofenceState>((ref) {
  final notifier = GeofenceNotifier();

  // Automatically check proximity whenever location changes.
  ref.listen<LocationState>(locationProvider, (prev, next) {
    if (next.userLocation != null) {
      notifier.checkProximity(next.userLocation!);
    }
  });

  return notifier;
});
