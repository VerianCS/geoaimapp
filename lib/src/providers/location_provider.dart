import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationState {
  final LatLng? userLocation;
  final bool isTracking;
  final bool isLoading;
  final String? error;

  LocationState({
    this.userLocation,
    this.isTracking = false,
    this.isLoading = false,
    this.error,
  });

  LocationState copyWith({
    LatLng? userLocation,
    bool? isTracking,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return LocationState(
      userLocation: userLocation ?? this.userLocation,
      isTracking: isTracking ?? this.isTracking,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class LocationNotifier extends StateNotifier<LocationState> {
  LocationNotifier() : super(LocationState());

  Future<void> determinePosition() async {
    state = state.copyWith(isLoading: true, clearError: true);

    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      state = state.copyWith(
        isLoading: false,
        error: 'Location services are disabled. Please enable GPS.',
      );
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        state = state.copyWith(
          isLoading: false,
          error: 'Location permission denied. Tap to open settings.',
        );
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      state = state.copyWith(
        isLoading: false,
        error: 'Location permission permanently denied. Tap to open settings.',
      );
      return;
    }

    try {
      final position = await Geolocator.getCurrentPosition();
      state = state.copyWith(
        userLocation: LatLng(position.latitude, position.longitude),
        isLoading: false,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to get location: ${e.toString()}',
      );
    }
  }

  void startTracking() {
    state = state.copyWith(isTracking: true);
    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((Position position) {
      state = state.copyWith(
        userLocation: LatLng(position.latitude, position.longitude),
      );
    });
  }
}

final locationProvider = StateNotifierProvider<LocationNotifier, LocationState>((ref) {
  return LocationNotifier();
});
