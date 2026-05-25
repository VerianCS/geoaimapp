import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/geocoding_service.dart';
import '../services/mbtiles_service.dart';
import '../services/tile_cache_service.dart';
import '../services/routing_service.dart';

final geocodingServiceProvider = Provider<GeocodingService>((ref) {
  return GeocodingService();
});

final mbtilesServiceProvider = Provider<MbtilesService>((ref) {
  final service = MbtilesService();
  ref.onDispose(() => service.close());
  return service;
});

final tileCacheServiceProvider = Provider<TileCacheService>((ref) {
  return TileCacheService();
});

final routingServiceProvider = Provider<RoutingService>((ref) {
  return RoutingService();
});
