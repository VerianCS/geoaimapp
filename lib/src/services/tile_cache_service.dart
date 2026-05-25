import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:dio_cache_interceptor_file_store/dio_cache_interceptor_file_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class TileCacheService {
  Dio? _dio;
  String? _cachePath;

  Dio get dio {
    if (_dio == null) {
      throw StateError('TileCacheService must be initialized before use');
    }
    return _dio!;
  }

  Future<void> init() async {
    if (_dio != null) return;

    final cacheDir = await getTemporaryDirectory();
    final cachePath = p.join(cacheDir.path, 'tile_cache');
    _cachePath = cachePath;

    await Directory(cachePath).create(recursive: true);

    final cacheOptions = CacheOptions(
      store: FileCacheStore(cachePath),
      policy: CachePolicy.forceCache,
      // Serve stale cache on ANY error (including 403) to avoid hammering the server
      hitCacheOnErrorExcept: [401],
      maxStale: const Duration(days: 30),
      priority: CachePriority.normal,
    );

    _dio = Dio(
      BaseOptions(
        headers: {
          'User-Agent': 'GeoAim/1.0 (Flutter map app; https://github.com/geoaim)',
        },
        // Reasonable timeout so slow tiles don't pile up
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    )
      ..interceptors.add(_RateLimitInterceptor())
      ..interceptors.add(DioCacheInterceptor(options: cacheOptions));
  }

  Future<Uint8List> fetchTile(Uri uri) async {
    final response = await dio.getUri(
      uri,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data as List<int>);
  }

  /// Approximate size of the tile cache directory in bytes.
  Future<int> getCacheSize() async {
    if (_cachePath == null) return 0;
    final dir = Directory(_cachePath!);
    if (!await dir.exists()) return 0;
    int total = 0;
    await for (final entity in dir.list(recursive: true)) {
      if (entity is File) {
        total += await entity.length();
      }
    }
    return total;
  }

  /// Delete all cached tiles.
  Future<void> clearCache() async {
    if (_cachePath == null) return;
    final dir = Directory(_cachePath!);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
      await dir.create(recursive: true);
    }
  }
}

/// Rate-limit interceptor — enforces a minimum gap between requests to
/// respect OSM's tile usage policy (max ~2 requests/sec for bursts).
class _RateLimitInterceptor extends Interceptor {
  static const _minInterval = Duration(milliseconds: 50);
  static const _maxConcurrent = 6;

  DateTime _lastRequest = DateTime(2000);
  int _activeRequests = 0;
  final _queue = <Completer<void>>[];

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // If too many concurrent requests, wait in line
    while (_activeRequests >= _maxConcurrent) {
      final c = Completer<void>();
      _queue.add(c);
      await c.future;
    }

    // Throttle: wait if the last request was too recent
    final elapsed = DateTime.now().difference(_lastRequest);
    if (elapsed < _minInterval) {
      await Future<void>.delayed(_minInterval - elapsed);
    }

    _activeRequests++;
    _lastRequest = DateTime.now();
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _release();
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _release();
    handler.next(err);
  }

  void _release() {
    _activeRequests--;
    if (_queue.isNotEmpty) {
      _queue.removeAt(0).complete();
    }
  }
}

class CachedTileProvider extends TileProvider {
  final TileCacheService tileCacheService;

  CachedTileProvider({required this.tileCacheService});

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final url = getTileUrl(coordinates, options);
    return CachedImageProvider(Uri.parse(url), tileCacheService: tileCacheService);
  }
}

class CachedImageProvider extends ImageProvider<CachedImageProvider> {
  final Uri url;
  final TileCacheService tileCacheService;

  CachedImageProvider(this.url, {required this.tileCacheService});

  @override
  Future<CachedImageProvider> obtainKey(ImageConfiguration configuration) {
    return Future.value(this);
  }

  @override
  ImageStreamCompleter loadImage(CachedImageProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      debugLabel: key.url.toString(),
    );
  }

  Future<ui.Codec> _loadAsync(CachedImageProvider key, ImageDecoderCallback decode) async {
    final bytes = await tileCacheService.fetchTile(key.url);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is CachedImageProvider && url == other.url;

  @override
  int get hashCode => url.hashCode;
}
