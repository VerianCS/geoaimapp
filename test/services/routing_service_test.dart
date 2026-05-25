import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

import 'package:geoaim/src/services/routing_service.dart';

/// Builds a minimal but realistic OSRM JSON response.
String _osrmResponse({
  double distance = 12345.6,
  double duration = 890.0,
  List<List<double>>? coords,
  String code = 'Ok',
}) {
  final geometry = coords ??
      [
        [-122.4194, 37.7749],
        [-122.4100, 37.7800],
        [-122.4000, 37.7850],
      ];

  return json.encode({
    'code': code,
    'routes': [
      {
        'distance': distance,
        'duration': duration,
        'geometry': {
          'type': 'LineString',
          'coordinates': geometry,
        },
        'legs': [
          {
            'summary': 'Main St',
            'steps': [
              {
                'distance': 500.0,
                'duration': 45.0,
                'name': 'Market St',
                'maneuver': {
                  'type': 'depart',
                  'modifier': '',
                  'location': [-122.4194, 37.7749],
                },
              },
              {
                'distance': 1200.0,
                'duration': 120.0,
                'name': 'Main St',
                'maneuver': {
                  'type': 'turn',
                  'modifier': 'left',
                  'location': [-122.4100, 37.7800],
                },
              },
              {
                'distance': 0.0,
                'duration': 0.0,
                'name': '',
                'maneuver': {
                  'type': 'arrive',
                  'modifier': '',
                  'location': [-122.4000, 37.7850],
                },
              },
            ],
          },
        ],
      },
    ],
  });
}

void main() {
  group('RouteStep', () {
    test('fromJson parses correctly', () {
      final json = {
        'distance': 500.0,
        'duration': 45.0,
        'name': 'Market St',
        'maneuver': {
          'type': 'turn',
          'modifier': 'left',
          'location': [-122.4194, 37.7749],
        },
      };

      final step = RouteStep.fromJson(json);
      expect(step.distanceM, 500.0);
      expect(step.durationS, 45.0);
      expect(step.name, 'Market St');
      expect(step.maneuverType, 'turn');
      expect(step.maneuverModifier, 'left');
      expect(step.instruction, 'Turn Left onto Market St');
      expect(step.maneuverLocation.latitude, closeTo(37.7749, 0.001));
      expect(step.maneuverLocation.longitude, closeTo(-122.4194, 0.001));
    });

    test('instruction variants', () {
      RouteStep makeStep(String type, String modifier, String name) {
        return RouteStep.fromJson({
          'distance': 100.0,
          'duration': 10.0,
          'name': name,
          'maneuver': {
            'type': type,
            'modifier': modifier,
            'location': [0.0, 0.0],
          },
        });
      }

      expect(makeStep('depart', '', 'A St').instruction, 'Head onto A St');
      expect(makeStep('depart', '', '').instruction, 'Head');
      expect(makeStep('arrive', '', '').instruction, 'Arrive at destination');
      expect(makeStep('turn', 'right', 'B St').instruction,
          'Turn Right onto B St');
      expect(makeStep('fork', 'left', '').instruction,
          'Take the Left fork');
      expect(makeStep('roundabout', '', 'C Ave').instruction,
          'Enter roundabout, exit onto C Ave');
      expect(makeStep('end of road', 'right', '').instruction,
          'At end of road, turn Right');
      expect(makeStep('merge', 'left', 'Highway').instruction,
          'Merge Left onto Highway');
      expect(makeStep('new name', '', 'New Rd').instruction,
          'Continue onto New Rd');
      expect(makeStep('continue', '', '').instruction, 'Continue');
    });
  });

  group('RouteResult', () {
    test('distanceText formats metres', () {
      const result = RouteResult(
        geometry: [],
        distanceM: 750,
        durationS: 60,
        steps: [],
        summary: '',
      );
      expect(result.distanceText, '750 m');
    });

    test('distanceText formats kilometres', () {
      const result = RouteResult(
        geometry: [],
        distanceM: 12345.6,
        durationS: 60,
        steps: [],
        summary: '',
      );
      expect(result.distanceText, '12.3 km');
    });

    test('durationText formats minutes', () {
      const result = RouteResult(
        geometry: [],
        distanceM: 100,
        durationS: 1500,
        steps: [],
        summary: '',
      );
      expect(result.durationText, '25 min');
    });

    test('durationText formats hours and minutes', () {
      const result = RouteResult(
        geometry: [],
        distanceM: 100,
        durationS: 5400,
        steps: [],
        summary: '',
      );
      expect(result.durationText, '1 h 30 min');
    });

    test('durationText formats exact hours', () {
      const result = RouteResult(
        geometry: [],
        distanceM: 100,
        durationS: 7200,
        steps: [],
        summary: '',
      );
      expect(result.durationText, '2 h');
    });
  });

  group('RoutingService', () {
    test('getRoute returns RouteResult on success', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, contains('/route/v1/driving/'));
        expect(request.url.queryParameters['geometries'], 'geojson');
        expect(request.url.queryParameters['steps'], 'true');
        return http.Response(_osrmResponse(), 200);
      });

      final service = RoutingService(client: mockClient);
      final result = await service.getRoute(
        const LatLng(37.7749, -122.4194),
        const LatLng(37.7850, -122.4000),
      );

      expect(result, isNotNull);
      expect(result!.geometry.length, 3);
      expect(result.distanceM, 12345.6);
      expect(result.durationS, 890.0);
      expect(result.steps.length, 3);
      expect(result.summary, 'Main St');
    });

    test('getRoute includes waypoints in URL', () async {
      final mockClient = MockClient((request) async {
        // origin;waypoint;destination → 3 coordinate pairs
        final coordPart = request.url.pathSegments.last;
        final pairs = coordPart.split(';');
        expect(pairs.length, 3);
        return http.Response(_osrmResponse(), 200);
      });

      final service = RoutingService(client: mockClient);
      await service.getRoute(
        const LatLng(37.0, -122.0),
        const LatLng(38.0, -121.0),
        waypoints: [const LatLng(37.5, -121.5)],
      );
    });

    test('getRoute returns null on non-200 status', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Server error', 500);
      });

      final service = RoutingService(client: mockClient);
      final result = await service.getRoute(
        const LatLng(37.7749, -122.4194),
        const LatLng(37.7850, -122.4000),
      );
      expect(result, isNull);
    });

    test('getRoute returns null on OSRM error code', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          json.encode({'code': 'NoRoute', 'routes': []}),
          200,
        );
      });

      final service = RoutingService(client: mockClient);
      final result = await service.getRoute(
        const LatLng(37.7749, -122.4194),
        const LatLng(37.7850, -122.4000),
      );
      expect(result, isNull);
    });

    test('getRoute returns null on network error', () async {
      final mockClient = MockClient((request) async {
        throw Exception('No internet');
      });

      final service = RoutingService(client: mockClient);
      final result = await service.getRoute(
        const LatLng(37.7749, -122.4194),
        const LatLng(37.7850, -122.4000),
      );
      expect(result, isNull);
    });

    test('coordinate order is lon,lat in URL', () async {
      final mockClient = MockClient((request) async {
        final coordPart = request.url.pathSegments.last;
        // First pair: origin (lon=-122.4194, lat=37.7749)
        expect(coordPart, startsWith('-122.4194,37.7749'));
        return http.Response(_osrmResponse(), 200);
      });

      final service = RoutingService(client: mockClient);
      await service.getRoute(
        const LatLng(37.7749, -122.4194),
        const LatLng(37.7850, -122.4000),
      );
    });
  });
}
