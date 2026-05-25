import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// A single manoeuvre instruction along a route.
class RouteStep {
  /// Human-readable instruction (e.g. "Turn left onto Main St")
  final String instruction;

  /// Distance of this step in metres.
  final double distanceM;

  /// Duration of this step in seconds.
  final double durationS;

  /// Manoeuvre type from OSRM (e.g. "turn", "depart", "arrive").
  final String maneuverType;

  /// Manoeuvre modifier (e.g. "left", "right", "straight").
  final String maneuverModifier;

  /// The location where the manoeuvre occurs.
  final LatLng maneuverLocation;

  /// Street / road name for this step (may be empty).
  final String name;

  const RouteStep({
    required this.instruction,
    required this.distanceM,
    required this.durationS,
    required this.maneuverType,
    required this.maneuverModifier,
    required this.maneuverLocation,
    required this.name,
  });

  factory RouteStep.fromJson(Map<String, dynamic> json) {
    final maneuver = json['maneuver'] as Map<String, dynamic>;
    final location = maneuver['location'] as List;
    return RouteStep(
      instruction: _buildInstruction(
        maneuver['type'] as String? ?? '',
        maneuver['modifier'] as String? ?? '',
        json['name'] as String? ?? '',
      ),
      distanceM: (json['distance'] as num).toDouble(),
      durationS: (json['duration'] as num).toDouble(),
      maneuverType: maneuver['type'] as String? ?? '',
      maneuverModifier: maneuver['modifier'] as String? ?? '',
      maneuverLocation: LatLng(
        (location[1] as num).toDouble(),
        (location[0] as num).toDouble(),
      ),
      name: json['name'] as String? ?? '',
    );
  }

  static String _buildInstruction(String type, String modifier, String name) {
    final road = name.isNotEmpty ? ' onto $name' : '';
    switch (type) {
      case 'depart':
        return 'Head$road';
      case 'arrive':
        return 'Arrive at destination$road';
      case 'turn':
        return 'Turn ${_capitalize(modifier)}$road';
      case 'new name':
        return 'Continue$road';
      case 'merge':
        return 'Merge ${_capitalize(modifier)}$road';
      case 'fork':
        return 'Take the ${_capitalize(modifier)} fork$road';
      case 'roundabout':
      case 'rotary':
        return 'Enter roundabout, exit$road';
      case 'end of road':
        return 'At end of road, turn ${_capitalize(modifier)}$road';
      case 'continue':
        return 'Continue$road';
      default:
        return modifier.isNotEmpty
            ? '${_capitalize(type)} ${_capitalize(modifier)}$road'
            : '${_capitalize(type)}$road';
    }
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

/// Decoded route returned from the routing engine.
class RouteResult {
  /// Geometry polyline as a list of coordinates.
  final List<LatLng> geometry;

  /// Total distance in metres.
  final double distanceM;

  /// Total duration in seconds.
  final double durationS;

  /// Turn-by-turn steps.
  final List<RouteStep> steps;

  /// Human-readable summary of the route.
  final String summary;

  const RouteResult({
    required this.geometry,
    required this.distanceM,
    required this.durationS,
    required this.steps,
    required this.summary,
  });

  /// Formatted distance string.
  String get distanceText {
    if (distanceM < 1000) return '${distanceM.round()} m';
    return '${(distanceM / 1000).toStringAsFixed(1)} km';
  }

  /// Formatted ETA string.
  String get durationText {
    final mins = (durationS / 60).round();
    if (mins < 60) return '$mins min';
    final hrs = mins ~/ 60;
    final rem = mins % 60;
    return rem > 0 ? '$hrs h $rem min' : '$hrs h';
  }
}

/// Service that queries the public OSRM demo server for driving directions.
///
/// For production use, swap the base URL to a self-hosted OSRM or a
/// commercial routing API (GraphHopper, Mapbox, etc.).
class RoutingService {
  final http.Client _client;
  final String _baseUrl;

  RoutingService({
    http.Client? client,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? 'https://router.project-osrm.org';

  /// Fetch a route between [origin] and [destination].
  ///
  /// Optionally pass [waypoints] for intermediate stops.
  /// Returns `null` on failure.
  Future<RouteResult?> getRoute(
    LatLng origin,
    LatLng destination, {
    List<LatLng>? waypoints,
    String profile = 'driving',
  }) async {
    final coords = <LatLng>[origin, ...?waypoints, destination];
    final coordStr =
        coords.map((c) => '${c.longitude},${c.latitude}').join(';');

    final uri = Uri.parse(
      '$_baseUrl/route/v1/$profile/$coordStr'
      '?overview=full&geometries=geojson&steps=true',
    );

    try {
      final resp = await _client.get(
        uri,
        headers: {'User-Agent': 'geoaim-app/1.0'},
      );

      if (resp.statusCode != 200) {
        debugPrint('OSRM returned ${resp.statusCode}');
        return null;
      }

      final body = json.decode(resp.body) as Map<String, dynamic>;
      if (body['code'] != 'Ok') {
        debugPrint('OSRM error: ${body['code']}');
        return null;
      }

      final route = (body['routes'] as List).first as Map<String, dynamic>;
      return _parseRoute(route);
    } catch (e) {
      debugPrint('Routing error: $e');
      return null;
    }
  }

  RouteResult _parseRoute(Map<String, dynamic> route) {
    // Decode GeoJSON LineString geometry.
    final geojson = route['geometry'] as Map<String, dynamic>;
    final coordList = geojson['coordinates'] as List;
    final geometry = coordList.map<LatLng>((c) {
      final pair = c as List;
      return LatLng(
        (pair[1] as num).toDouble(),
        (pair[0] as num).toDouble(),
      );
    }).toList();

    // Flatten steps from all legs.
    final legs = route['legs'] as List;
    final steps = <RouteStep>[];
    for (final leg in legs) {
      final legSteps = (leg as Map<String, dynamic>)['steps'] as List;
      for (final s in legSteps) {
        steps.add(RouteStep.fromJson(s as Map<String, dynamic>));
      }
    }

    // Build a summary from leg summaries.
    final summaryParts = legs
        .map((l) => (l as Map<String, dynamic>)['summary'] as String? ?? '')
        .where((s) => s.isNotEmpty);
    final summary =
        summaryParts.isNotEmpty ? summaryParts.join(' → ') : 'Route';

    return RouteResult(
      geometry: geometry,
      distanceM: (route['distance'] as num).toDouble(),
      durationS: (route['duration'] as num).toDouble(),
      steps: steps,
      summary: summary,
    );
  }
}
