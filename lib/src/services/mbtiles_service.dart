import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:latlong2/latlong.dart';

class MbtilesMetadata {
  final String? name;
  final String? description;
  final String? format;
  final String? scheme; // xyz or tms
  final double? minZoom;
  final double? maxZoom;
  final LatLngBounds? bounds;

  MbtilesMetadata({
    this.name,
    this.description,
    this.format,
    this.scheme,
    this.minZoom,
    this.maxZoom,
    this.bounds,
  });
}

class MbtilesService {
  sqlite3.Database? _database;
  String? _path;
  MbtilesMetadata? _metadata;

  sqlite3.Database? get database => _database;
  String? get path => _path;
  bool get isOpen => _database != null;
  MbtilesMetadata? get metadata => _metadata;
  LatLngBounds? get bounds => _metadata?.bounds;

  void open(String path) {
    close();

    // 1. Prevent SQLite from silently creating an empty DB if the path is invalid
    final file = File(path);
    if (!file.existsSync()) {
      throw FileSystemException(
        "MBTiles file does not exist at path: $path",
        path,
      );
    }

    // 2. Open in Read-Only mode to protect the source
    _database = sqlite3.sqlite3.open(path, mode: sqlite3.OpenMode.readOnly);
    _path = path;
    _loadMetadata();
  }

  void close() {
    _database?.close();
    _database = null;
    _path = null;
    _metadata = null;
  }

  void _loadMetadata() {
    if (_database == null) return;

    try {
      final results = _database!.select('SELECT name, value FROM metadata');
      String? name, description, format, scheme;
      double? minZoom, maxZoom;
      LatLngBounds? bounds;

      for (final row in results) {
        final key = row['name'] as String;
        final value = row['value'] as String;

        switch (key) {
          case 'name':
            name = value;
            break;
          case 'description':
            description = value;
            break;
          case 'format':
            format = value;
            break;
          case 'scheme':
            scheme = value; // Often "tms" or "xyz"
            break;
          case 'minzoom':
            minZoom = double.tryParse(value);
            break;
          case 'maxzoom':
            maxZoom = double.tryParse(value);
            break;
          case 'bounds':
            final parts = value.split(',').map(double.tryParse).toList();
            if (parts.length == 4 && !parts.contains(null)) {
              bounds = LatLngBounds(
                LatLng(parts[1]!, parts[0]!),
                LatLng(parts[3]!, parts[2]!),
              );
            }
            break;
        }
      }

      _metadata = MbtilesMetadata(
        name: name,
        description: description,
        format: format,
        scheme: scheme,
        minZoom: minZoom,
        maxZoom: maxZoom,
        bounds: bounds,
      );

      // Warning helper for Vector Tile configurations
      if (format == 'pbf' || format == 'mvt') {
        debugPrint(
          'WARNING: This MBTiles file contains Vector Tiles (MVT/PBF). '
          'Standard Flutter Map TileLayers cannot render vector formats natively.',
        );
      }
    } catch (e) {
      debugPrint('Error loading MBTiles metadata: $e');
    }
  }
}

/// A Custom TileProvider to read tiles from a local SQLite MBTiles file.
class MbtilesTileProvider extends TileProvider {
  final sqlite3.Database database;
  final bool useTms; // True for inverted Y (TMS), False for Standard Y (XYZ)

  MbtilesTileProvider({required this.database, this.useTms = true});

  bool _isValidRasterImage(Uint8List bytes) {
    if (bytes.length < 4) return false;
    // PNG format
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }
    // JPEG/JFIF format
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return true;
    }
    // WebP/RIFF format
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    // GIF format
    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return true;
    }
    return false;
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final z = coordinates.z;
    final x = coordinates.x;
    final y = coordinates.y;

    // Handle coordinate system configuration
    final queryY = useTms ? (1 << z) - 1 - y : y;

    try {
      // Use database.select helper to avoid rebuilding/releasing prepared statements per tile.
      final result = database.select(
        'SELECT tile_data FROM tiles WHERE zoom_level = ? AND tile_column = ? AND tile_row = ?',
        [z, x, queryY],
      );

      if (result.isNotEmpty) {
        final row = result.first;
        final data = row['tile_data'];

        Uint8List? bytes;
        if (data is List<int>) {
          bytes = Uint8List.fromList(data);
        } else if (data is Uint8List) {
          bytes = data;
        }

        if (bytes != null && _isValidRasterImage(bytes)) {
          return MemoryImage(bytes);
        }
      }
    } catch (e) {
      debugPrint('Error reading MBTiles: $e');
    }

    // Return a TRULY transparent 1x1 pixel instead of a green pixel
    return MemoryImage(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+P+/HgAFhAJ/wlseKgAAAABJRU5ErkJggg==',
      ),
    );
  }
}
