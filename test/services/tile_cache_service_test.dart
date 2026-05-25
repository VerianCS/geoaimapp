import 'package:flutter_test/flutter_test.dart';

import 'package:geoaim/src/services/tile_cache_service.dart';

void main() {
  group('TileCacheService', () {
    test('dio throws StateError before init', () {
      final service = TileCacheService();
      expect(() => service.dio, throwsStateError);
    });

    // init() requires the filesystem (path_provider), so we test it
    // in integration tests rather than unit tests. Here we verify the
    // class interface and contract.

    test('getCacheSize returns 0 before init', () async {
      final service = TileCacheService();
      final size = await service.getCacheSize();
      expect(size, 0);
    });

    test('clearCache is safe before init', () async {
      final service = TileCacheService();
      // Should not throw
      await service.clearCache();
    });
  });

  group('_RateLimitInterceptor (via TileCacheService integration)', () {
    // The rate limiter is internal but we can verify its behavior
    // observationally through the service once initialized.
    // Full rate-limit testing is done in integration tests.

    test('class instantiates without error', () {
      final service = TileCacheService();
      expect(service, isNotNull);
    });
  });
}
