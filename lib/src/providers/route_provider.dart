import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../services/routing_service.dart';
import 'service_providers.dart';

/// State for the current route.
class RouteState {
  final LatLng? origin;
  final LatLng? destination;
  final RouteResult? route;
  final bool isLoading;
  final String? error;
  /// Index of the currently-highlighted step (for turn-by-turn).
  final int activeStepIndex;

  const RouteState({
    this.origin,
    this.destination,
    this.route,
    this.isLoading = false,
    this.error,
    this.activeStepIndex = 0,
  });

  RouteState copyWith({
    LatLng? origin,
    LatLng? destination,
    RouteResult? route,
    bool? isLoading,
    String? error,
    bool clearError = false,
    bool clearRoute = false,
    int? activeStepIndex,
  }) {
    return RouteState(
      origin: origin ?? this.origin,
      destination: destination ?? this.destination,
      route: clearRoute ? null : (route ?? this.route),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      activeStepIndex: activeStepIndex ?? this.activeStepIndex,
    );
  }

  bool get hasRoute => route != null;
}

class RouteNotifier extends StateNotifier<RouteState> {
  final RoutingService _routingService;

  RouteNotifier(this._routingService) : super(const RouteState());

  /// Calculate a route from [origin] to [destination].
  Future<void> calculateRoute(LatLng origin, LatLng destination) async {
    state = RouteState(
      origin: origin,
      destination: destination,
      isLoading: true,
    );

    try {
      final result = await _routingService.getRoute(origin, destination);
      if (result != null) {
        state = state.copyWith(
          route: result,
          isLoading: false,
          clearError: true,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'Could not find a route between these points.',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Routing failed: $e',
      );
    }
  }

  /// Recalculate using the current user location as origin.
  Future<void> recalculateFrom(LatLng newOrigin) async {
    if (state.destination == null) return;
    await calculateRoute(newOrigin, state.destination!);
  }

  /// Advance or set the active step index.
  void setActiveStep(int index) {
    if (state.route == null) return;
    final clamped = index.clamp(0, state.route!.steps.length - 1);
    state = state.copyWith(activeStepIndex: clamped);
  }

  /// Clear the current route.
  void clearRoute() {
    state = const RouteState();
  }
}

final routeProvider =
    StateNotifierProvider<RouteNotifier, RouteState>((ref) {
  final routingService = ref.watch(routingServiceProvider);
  return RouteNotifier(routingService);
});
