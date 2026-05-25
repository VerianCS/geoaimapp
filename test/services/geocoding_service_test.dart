import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:geoaim/src/services/geocoding_service.dart';

void main() {
  group('GeocodingService', () {
    group('search', () {
      test('returns results on success', () async {
        final mockClient = MockClient((request) async {
          expect(request.url.host, 'nominatim.openstreetmap.org');
          expect(request.url.path, '/search');
          expect(request.url.queryParameters['q'], 'San Francisco');

          return http.Response(
            json.encode([
              {
                'display_name': 'San Francisco, CA',
                'lat': '37.7749',
                'lon': '-122.4194',
              },
              {
                'display_name': 'San Francisco del Rincón',
                'lat': '21.0164',
                'lon': '-101.8548',
              },
            ]),
            200,
          );
        });

        final service = GeocodingService(client: mockClient);
        final results = await service.search('San Francisco');

        expect(results.length, 2);
        expect(results[0].displayName, 'San Francisco, CA');
        expect(results[0].lat, closeTo(37.7749, 0.001));
        expect(results[0].lon, closeTo(-122.4194, 0.001));
      });

      test('returns empty list for empty query', () async {
        final mockClient = MockClient((request) async {
          throw StateError('Should not make HTTP request for empty query');
        });

        final service = GeocodingService(client: mockClient);
        final results = await service.search('');
        expect(results, isEmpty);
      });

      test('returns empty list for whitespace query', () async {
        final mockClient = MockClient((request) async {
          throw StateError('Should not make HTTP request for whitespace query');
        });

        final service = GeocodingService(client: mockClient);
        final results = await service.search('   ');
        expect(results, isEmpty);
      });

      test('returns empty list on non-200 status', () async {
        final mockClient = MockClient((request) async {
          return http.Response('Rate limit', 429);
        });

        final service = GeocodingService(client: mockClient);
        final results = await service.search('test');
        expect(results, isEmpty);
      });

      test('returns empty list on network error', () async {
        final mockClient = MockClient((request) async {
          throw Exception('No internet');
        });

        final service = GeocodingService(client: mockClient);
        final results = await service.search('test');
        expect(results, isEmpty);
      });
    });

    group('reverseSearch', () {
      test('returns result on success', () async {
        final mockClient = MockClient((request) async {
          expect(request.url.path, '/reverse');
          expect(request.url.queryParameters['lat'], '37.7749');
          expect(request.url.queryParameters['lon'], '-122.4194');

          return http.Response(
            json.encode({
              'display_name': '123 Main St, San Francisco, CA',
              'lat': '37.7749',
              'lon': '-122.4194',
            }),
            200,
          );
        });

        final service = GeocodingService(client: mockClient);
        final result = await service.reverseSearch(37.7749, -122.4194);

        expect(result, isNotNull);
        expect(result!.displayName, '123 Main St, San Francisco, CA');
      });

      test('returns null on non-200 status', () async {
        final mockClient = MockClient((request) async {
          return http.Response('Error', 500);
        });

        final service = GeocodingService(client: mockClient);
        final result = await service.reverseSearch(0.0, 0.0);
        expect(result, isNull);
      });

      test('returns null on network error', () async {
        final mockClient = MockClient((request) async {
          throw Exception('Timeout');
        });

        final service = GeocodingService(client: mockClient);
        final result = await service.reverseSearch(0.0, 0.0);
        expect(result, isNull);
      });
    });
  });
}
