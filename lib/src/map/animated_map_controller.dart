import 'package:flutter/animation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Wraps a [MapController] to provide smooth animated transitions
/// for move, zoom, and rotate operations.
class AnimatedMapController {
  final MapController mapController;
  final TickerProvider vsync;

  AnimationController? _moveAnim;
  AnimationController? _rotateAnim;

  AnimatedMapController({
    required this.mapController,
    required this.vsync,
  });

  /// Smoothly animate the map to [dest] at [zoom].
  void animatedMove(
    LatLng dest,
    double zoom, {
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.easeInOutCubic,
  }) {
    final camera = mapController.camera;
    final latTween = Tween(begin: camera.center.latitude, end: dest.latitude);
    final lngTween = Tween(begin: camera.center.longitude, end: dest.longitude);
    final zoomTween = Tween(begin: camera.zoom, end: zoom);

    _moveAnim?.stop();
    _moveAnim?.dispose();
    _moveAnim = AnimationController(vsync: vsync, duration: duration);

    final curved = CurvedAnimation(parent: _moveAnim!, curve: curve);

    curved.addListener(() {
      mapController.move(
        LatLng(latTween.evaluate(curved), lngTween.evaluate(curved)),
        zoomTween.evaluate(curved),
      );
    });

    _moveAnim!.forward();
  }

  /// Smoothly animate zoom to [zoom] without changing the center.
  void animatedZoomTo(
    double zoom, {
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.easeOutCubic,
  }) {
    animatedMove(mapController.camera.center, zoom,
        duration: duration, curve: curve);
  }

  /// Smoothly animate rotation to [degrees] (0 = north-up).
  void animatedRotateTo(
    double degrees, {
    Duration duration = const Duration(milliseconds: 350),
    Curve curve = Curves.easeInOutCubic,
  }) {
    final startRotation = mapController.camera.rotation;

    _rotateAnim?.stop();
    _rotateAnim?.dispose();
    _rotateAnim = AnimationController(vsync: vsync, duration: duration);

    final curved = CurvedAnimation(parent: _rotateAnim!, curve: curve);
    final tween = Tween(begin: startRotation, end: degrees);

    curved.addListener(() {
      mapController.rotate(tween.evaluate(curved));
    });

    _rotateAnim!.forward();
  }

  void dispose() {
    _moveAnim?.stop();
    _moveAnim?.dispose();
    _rotateAnim?.stop();
    _rotateAnim?.dispose();
  }
}
