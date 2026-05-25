import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum MapLayerType {
  standard,
  satellite,
  terrain,
  hybrid,
}

final mapLayerProvider = StateProvider<MapLayerType>((ref) {
  return MapLayerType.standard;
});

extension MapLayerTypeX on MapLayerType {
  /// Primary tile URL template.
  String get url {
    switch (this) {
      case MapLayerType.standard:
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
      case MapLayerType.satellite:
      case MapLayerType.hybrid:
        return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
      case MapLayerType.terrain:
        return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}';
    }
  }

  /// Optional overlay URL for hybrid mode (road labels on satellite).
  String? get overlayUrl {
    if (this == MapLayerType.hybrid) {
      return 'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}';
    }
    return null;
  }

  /// Human-readable label.
  String get label {
    switch (this) {
      case MapLayerType.standard:
        return 'Standard';
      case MapLayerType.satellite:
        return 'Satellite';
      case MapLayerType.terrain:
        return 'Terrain';
      case MapLayerType.hybrid:
        return 'Hybrid';
    }
  }

  /// Representative icon.
  IconData get icon {
    switch (this) {
      case MapLayerType.standard:
        return Icons.map_outlined;
      case MapLayerType.satellite:
        return Icons.satellite_alt;
      case MapLayerType.terrain:
        return Icons.terrain;
      case MapLayerType.hybrid:
        return Icons.layers;
    }
  }

  /// Max native zoom level for the tile server.
  int get maxNativeZoom {
    switch (this) {
      case MapLayerType.standard:
        return 19;
      case MapLayerType.satellite:
      case MapLayerType.hybrid:
      case MapLayerType.terrain:
        return 18;
    }
  }
}
