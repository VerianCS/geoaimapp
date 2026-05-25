import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

class MeasureState {
  final List<LatLng> points;
  final bool isActive;

  MeasureState({this.points = const [], this.isActive = false});

  MeasureState copyWith({List<LatLng>? points, bool? isActive}) {
    return MeasureState(
      points: points ?? this.points,
      isActive: isActive ?? this.isActive,
    );
  }

  double get totalDistance {
    if (points.length < 2) return 0.0;
    const distance = Distance();
    double total = 0.0;
    for (int i = 0; i < points.length - 1; i++) {
      total += distance.as(LengthUnit.Meter, points[i], points[i + 1]);
    }
    return total;
  }
}

class MeasureNotifier extends StateNotifier<MeasureState> {
  MeasureNotifier() : super(MeasureState());

  void toggleActive() {
    state = state.copyWith(isActive: !state.isActive, points: []);
  }

  void addPoint(LatLng point) {
    if (state.isActive) {
      state = state.copyWith(points: [...state.points, point]);
    }
  }

  void clear() {
    state = state.copyWith(points: []);
  }
}

final measureProvider = StateNotifierProvider<MeasureNotifier, MeasureState>((ref) {
  return MeasureNotifier();
});
