import 'package:flutter_test/flutter_test.dart';
import 'package:geoaim/src/models/location_result.dart';

void main() {
  group('LocationResult', () {
    test('fromJson parses valid data', () {
      final result = LocationResult.fromJson({
        'display_name': 'New York, NY, USA',
        'lat': '40.7128',
        'lon': '-74.0060',
      });

      expect(result.displayName, 'New York, NY, USA');
      expect(result.lat, closeTo(40.7128, 0.001));
      expect(result.lon, closeTo(-74.0060, 0.001));
    });

    test('fromJson handles missing display_name', () {
      final result = LocationResult.fromJson({
        'lat': '40.7128',
        'lon': '-74.0060',
      });
      expect(result.displayName, '');
    });

    test('fromJson handles null lat/lon', () {
      final result = LocationResult.fromJson({
        'display_name': 'Test',
      });
      expect(result.lat, 0.0);
      expect(result.lon, 0.0);
    });

    test('fromJson handles numeric lat/lon (not string)', () {
      final result = LocationResult.fromJson({
        'display_name': 'Test',
        'lat': 40.7128,
        'lon': -74.0060,
      });
      expect(result.lat, closeTo(40.7128, 0.001));
      expect(result.lon, closeTo(-74.0060, 0.001));
    });

    test('fromJson handles invalid lat/lon strings', () {
      final result = LocationResult.fromJson({
        'display_name': 'Test',
        'lat': 'invalid',
        'lon': 'not_a_number',
      });
      expect(result.lat, 0.0);
      expect(result.lon, 0.0);
    });
  });
}
