import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/location_result.dart';

class GeocodingService {
  final http.Client _client;

  GeocodingService({http.Client? client}) : _client = client ?? http.Client();

  Future<List<LocationResult>> search(String query) async {
    if (query.trim().isEmpty) return [];
    
    try {
      final uri = Uri.parse(
          'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=8');
      
      final resp = await _client.get(
        uri, 
        headers: {'User-Agent': 'geoaim-app/1.0'}
      );

      if (resp.statusCode == 200) {
        final List data = json.decode(resp.body) as List;
        return data.map((e) => LocationResult.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      debugPrint("Search error: $e");
    }
    return [];
  }

  Future<LocationResult?> reverseSearch(double lat, double lon) async {
    try {
      final uri = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lon&format=json');
      
      final resp = await _client.get(
        uri, 
        headers: {'User-Agent': 'geoaim-app/1.0'}
      );

      if (resp.statusCode == 200) {
        final data = json.decode(resp.body) as Map<String, dynamic>;
        return LocationResult.fromJson(data);
      }
    } catch (e) {
      debugPrint("Reverse search error: $e");
    }
    return null;
  }
}
