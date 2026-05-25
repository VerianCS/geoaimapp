import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:url_launcher/url_launcher.dart';
import '../services/mbtiles_service.dart';
import '../services/tile_cache_service.dart';
import '../providers/service_providers.dart';
import '../providers/measure_provider.dart';
import '../providers/map_layer_provider.dart';
import '../providers/location_provider.dart';
import '../providers/route_provider.dart';
import '../providers/geofence_provider.dart';
import 'shimmer_loading.dart';
import 'map_search_bar.dart';
import 'location_bottom_sheet.dart';
import 'route_directions_sheet.dart';
import '../services/geocoding_service.dart';
import '../map/animated_map_controller.dart';
import 'responsive_layout.dart';

class MapViewer extends ConsumerStatefulWidget {
  final MapController mapController;
  final MbtilesService mbtilesService;
  final LatLng? selectedLocation;
  final GeocodingService geocodingService;
  final void Function(double lat, double lon)? onLocationSelected;
  final VoidCallback? onMenuTap;

  const MapViewer({
    super.key,
    required this.mapController,
    required this.mbtilesService,
    required this.geocodingService,
    this.selectedLocation,
    this.onLocationSelected,
    this.onMenuTap,
  });

  @override
  ConsumerState<MapViewer> createState() => _MapViewerState();
}

class _MapViewerState extends ConsumerState<MapViewer>
    with TickerProviderStateMixin {
  LatLng? _popupLocation;
  String? _popupAddress;
  LatLng? _currentCenter;
  bool _mapReady = false;
  late AnimationController _shimmerFadeController;
  late Animation<double> _shimmerFadeAnimation;
  late AnimatedMapController _animMapController;
  double _currentRotation = 0;

  @override
  void initState() {
    super.initState();
    _currentCenter = const LatLng(37.7749, -122.4194);

    _animMapController = AnimatedMapController(
      mapController: widget.mapController,
      vsync: this,
    );

    _shimmerFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _shimmerFadeAnimation = CurvedAnimation(
      parent: _shimmerFadeController,
      curve: Curves.easeOut,
    );

    // Mark map as ready after tiles have had time to load
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted) {
        setState(() => _mapReady = true);
        _shimmerFadeController.forward();
      }
    });

    // Request permission and start location updates
    Future.microtask(() {
      ref.read(locationProvider.notifier).determinePosition().then((_) {
        ref.read(locationProvider.notifier).startTracking();
      });
    });
  }

  @override
  void dispose() {
    _animMapController.dispose();
    _shimmerFadeController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MapViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mapController != oldWidget.mapController) {
      _animMapController.dispose();
      _animMapController = AnimatedMapController(
        mapController: widget.mapController,
        vsync: this,
      );
    }
    if (widget.selectedLocation != null &&
        widget.selectedLocation != oldWidget.selectedLocation) {
      _animMapController.animatedMove(widget.selectedLocation!, 15.0);
    }
  }

  Future<void> _handleTap(LatLng point) async {
    final measureState = ref.read(measureProvider);
    
    if (measureState.isActive) {
      ref.read(measureProvider.notifier).addPoint(point);
      return;
    }

    // Geofence adding mode
    final geoState = ref.read(geofenceProvider);
    if (geoState.isAddingFence) {
      ref.read(geofenceProvider.notifier).addFence(point);
      return;
    }

    setState(() {
      _popupLocation = point;
      _popupAddress = 'Loading address...';
    });

    try {
      final geocodingService = ref.read(geocodingServiceProvider);
      final result = await geocodingService.reverseSearch(point.latitude, point.longitude);
      
      if (mounted) {
        setState(() {
          _popupAddress = result?.displayName ?? 'Address not found';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _popupAddress = 'Error fetching address';
        });
      }
    }
  }

  void _goToUserLocation() {
    final userLocation = ref.read(locationProvider).userLocation;
    if (userLocation != null) {
      _animMapController.animatedMove(userLocation, 15.0);
    } else {
      ref.read(locationProvider.notifier).determinePosition().then((_) {
        final loc = ref.read(locationProvider).userLocation;
        if (loc != null) {
          _animMapController.animatedMove(loc, 15.0);
        }
      });
    }
  }

  void _routeToLocation(LatLng destination) {
    final userLoc = ref.read(locationProvider).userLocation;
    if (userLoc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Waiting for GPS location…')),
      );
      return;
    }
    ref.read(routeProvider.notifier).calculateRoute(userLoc, destination);
  }

  void _checkGeofenceAlerts() {
    final event = ref.read(geofenceProvider).lastEvent;
    if (event != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final action = event.entered ? 'Entered' : 'Exited';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  event.entered ? Icons.login : Icons.logout,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('$action geofence: ${event.fence.label}'),
                ),
              ],
            ),
            backgroundColor: event.entered ? Colors.green : Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
        ref.read(geofenceProvider.notifier).clearEvent();
      });
    }
  }

  void _showGeofenceOptions(Geofence fence) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Theme.of(ctx)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.fence),
                title: Text(fence.label),
                subtitle: Text(
                  'Radius: ${fence.radiusM.round()} m  ·  '
                  '${fence.isInside ? "Inside" : "Outside"}',
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  fence.alertsEnabled
                      ? Icons.notifications_active
                      : Icons.notifications_off,
                ),
                title: Text(fence.alertsEnabled
                    ? 'Disable alerts'
                    : 'Enable alerts'),
                onTap: () {
                  ref.read(geofenceProvider.notifier).toggleAlerts(fence.id);
                  Navigator.pop(ctx);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Delete geofence',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  ref.read(geofenceProvider.notifier).removeFence(fence.id);
                  Navigator.pop(ctx);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final usingMbtiles = widget.mbtilesService.isOpen;
    final tileCacheService = ref.watch(tileCacheServiceProvider);
    final measureState = ref.watch(measureProvider);
    final mapLayerType = ref.watch(mapLayerProvider);
    final locationState = ref.watch(locationProvider);
    final routeState = ref.watch(routeProvider);
    final geofenceState = ref.watch(geofenceProvider);
    final layout = ResponsiveLayout.of(context);
    final isExpanded = layout == LayoutSize.expanded;
    final searchBarMaxWidth = ResponsiveLayout.searchBarMaxWidth(context);
    final searchPadding = ResponsiveLayout.searchBarHorizontalPadding(context);
    final hasSheet = (_popupLocation ?? widget.selectedLocation) != null;
    final hasRoute = routeState.hasRoute;

    // ── Show geofence alert snackbar ──
    _checkGeofenceAlerts();

    return Stack(
      children: [
        FlutterMap(
          mapController: widget.mapController,
          options: MapOptions(
            initialCenter: const LatLng(37.7749, -122.4194),
            initialZoom: 5.0,
            maxZoom: 20.0,
            minZoom: 3.0,
            onPositionChanged: (position, hasGesture) {
              setState(() {
                _currentCenter = position.center;
                _currentRotation = position.rotation;
              });
            },
            onTap: (_, point) => _handleTap(point),
          ),
          children: [
            TileLayer(
              urlTemplate: usingMbtiles
                  ? null
                  : mapLayerType.url,
              userAgentPackageName: 'GeoAim/1.0',
              maxZoom: 20,
              maxNativeZoom: mapLayerType.maxNativeZoom,
              tileProvider: usingMbtiles && widget.mbtilesService.database != null
                  ? MbtilesTileProvider(database: widget.mbtilesService.database!)
                  : CachedTileProvider(tileCacheService: tileCacheService),
            ),
            // Road labels overlay for hybrid mode
            if (!usingMbtiles && mapLayerType.overlayUrl != null)
              TileLayer(
                urlTemplate: mapLayerType.overlayUrl,
                userAgentPackageName: 'GeoAim/1.0',
                maxZoom: 20,
                maxNativeZoom: 18,
                tileProvider: CachedTileProvider(tileCacheService: tileCacheService),
              ),
            // ── Route polyline ──
            if (routeState.route != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routeState.route!.geometry,
                    strokeWidth: 6,
                    color: Colors.indigo.withValues(alpha: 0.85),
                  ),
                  // Lighter border for visibility
                  Polyline(
                    points: routeState.route!.geometry,
                    strokeWidth: 10,
                    color: Colors.indigo.withValues(alpha: 0.2),
                  ),
                ],
              ),
            // ── Geofence circles ──
            if (geofenceState.fences.isNotEmpty)
              CircleLayer(
                circles: geofenceState.fences.map((f) {
                  final inside = f.isInside;
                  return CircleMarker(
                    point: f.center,
                    radius: f.radiusM,
                    useRadiusInMeter: true,
                    color: (inside ? Colors.green : Colors.orange)
                        .withValues(alpha: 0.15),
                    borderColor: inside ? Colors.green : Colors.orange,
                    borderStrokeWidth: 2,
                  );
                }).toList(),
              ),
            if (measureState.points.isNotEmpty)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: measureState.points,
                    strokeWidth: 4,
                    color: Colors.blue.withValues(alpha: 0.7),
                  ),
                ],
              ),
            if (measureState.points.isNotEmpty)
              MarkerLayer(
                markers: measureState.points.map((p) => Marker(
                  point: p,
                  width: 10,
                  height: 10,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.blue,
                      shape: BoxShape.circle,
                    ),
                  ),
                )).toList(),
              ),
            MarkerLayer(
              markers: [
                // User location marker
                if (locationState.userLocation != null)
                  Marker(
                    point: locationState.userLocation!,
                    width: 40,
                    height: 40,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.3),
                            shape: BoxShape.circle,
                          ),
                        ),
                        Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(
                            color: Colors.blue,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: Colors.black26, blurRadius: 4)
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                // Search result / Tap marker
                if (widget.selectedLocation != null)
                  Marker(
                    point: widget.selectedLocation!,
                    width: 40,
                    height: 40,
                    child: GestureDetector(
                      onTap: () => _handleTap(widget.selectedLocation!),
                      child: const Icon(Icons.location_on, color: Colors.red, size: 40),
                    ),
                  ),
                if (_popupLocation != null && _popupLocation != widget.selectedLocation)
                  Marker(
                    point: _popupLocation!,
                    width: 40,
                    height: 40,
                    child: const Icon(Icons.location_on, color: Colors.orange, size: 40),
                  ),
                // Route origin / destination markers
                if (routeState.origin != null)
                  Marker(
                    point: routeState.origin!,
                    width: 32,
                    height: 32,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.trip_origin, color: Colors.white, size: 16),
                    ),
                  ),
                if (routeState.destination != null)
                  Marker(
                    point: routeState.destination!,
                    width: 32,
                    height: 32,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.flag, color: Colors.white, size: 16),
                    ),
                  ),
                // Geofence center markers
                ...geofenceState.fences.map((f) => Marker(
                  point: f.center,
                  width: 28,
                  height: 28,
                  child: Tooltip(
                    message: '${f.label} (${f.radiusM.round()}m)',
                    child: GestureDetector(
                      onLongPress: () => _showGeofenceOptions(f),
                      child: Container(
                        decoration: BoxDecoration(
                          color: f.isInside ? Colors.green : Colors.orange,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.fence, color: Colors.white, size: 14),
                      ),
                    ),
                  ),
                )),
              ],
            ),
          ],
        ),
        // Distance display overlay (below search bar)
        if (measureState.isActive && measureState.points.length >= 2)
          Positioned(
            top: 80,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.straighten, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      measureState.totalDistance >= 1000
                          ? '${(measureState.totalDistance / 1000).toStringAsFixed(2)} km'
                          : '${measureState.totalDistance.toStringAsFixed(0)} m',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    if (measureState.points.length > 2) ...[
                      const SizedBox(width: 12),
                      Container(
                        width: 1,
                        height: 16,
                        color: Colors.white54,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${measureState.points.length} pts',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        // ── Compass (top-right, fades in when map is rotated) ──
        Positioned(
          right: isExpanded ? 24 : 16,
          top: 80,
          child: AnimatedOpacity(
            opacity: _currentRotation.abs() > 1.0 ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: _currentRotation.abs() <= 1.0,
              child: _MapCompass(
                rotation: _currentRotation,
                onPressed: () => _animMapController.animatedRotateTo(0),
              ),
            ),
          ),
        ),
        // Control buttons
        Positioned(
          right: isExpanded ? 24 : 16,
          bottom: ResponsiveLayout.controlButtonsBottom(
            context,
            hasBottomSheet: hasSheet && !isExpanded,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Layer picker
              _MapLayerPicker(
                currentLayer: mapLayerType,
                isUsingMbtiles: usingMbtiles,
                onLayerChanged: (type) {
                  ref.read(mapLayerProvider.notifier).state = type;
                },
              ),
              const SizedBox(height: 12),
              // Zoom controls
              _MapZoomButtons(
                onZoomIn: () {
                  final zoom =
                      (widget.mapController.camera.zoom + 1).clamp(3.0, 20.0);
                  _animMapController.animatedZoomTo(zoom);
                },
                onZoomOut: () {
                  final zoom =
                      (widget.mapController.camera.zoom - 1).clamp(3.0, 20.0);
                  _animMapController.animatedZoomTo(zoom);
                },
              ),
              const SizedBox(height: 12),
              // Center on user
              FloatingActionButton.small(
                heroTag: 'location_btn',
                onPressed: _goToUserLocation,
                child: const Icon(Icons.my_location),
              ),
              const SizedBox(height: 12),
              FloatingActionButton.small(
                heroTag: 'measure_btn',
                onPressed: () => ref.read(measureProvider.notifier).toggleActive(),
                backgroundColor: measureState.isActive ? Colors.blue : null,
                child: Icon(measureState.isActive ? Icons.straighten : Icons.straighten_outlined),
              ),
              const SizedBox(height: 12),
              // Geofence add button
              FloatingActionButton.small(
                heroTag: 'geofence_btn',
                onPressed: () =>
                    ref.read(geofenceProvider.notifier).toggleAddingMode(),
                backgroundColor:
                    geofenceState.isAddingFence ? Colors.orange : null,
                child: Icon(geofenceState.isAddingFence
                    ? Icons.fence
                    : Icons.add_location_alt_outlined),
              ),
              if (measureState.isActive) ...[
                const SizedBox(height: 12),
                FloatingActionButton.small(
                  heroTag: 'clear_measure_btn',
                  onPressed: () => ref.read(measureProvider.notifier).clear(),
                  child: const Icon(Icons.delete_outline),
                ),
              ],
            ],
          ),
        ),
        // Coordinates overlay
        Positioned(
          bottom: isExpanded ? 16 : 16,
          left: isExpanded ? 16 : 16,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: isExpanded ? 280 : 240,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              'Lat: ${_currentCenter?.latitude.toStringAsFixed(4)}, Lon: ${_currentCenter?.longitude.toStringAsFixed(4)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ),
        // ── Location details: bottom sheet (compact) or side card (expanded) ──
        if (isExpanded)
          Positioned(
            right: 16,
            top: 80,
            bottom: 16,
            width: ResponsiveLayout.sidePanelWidth(context),
            child: _LocationSideCard(
              location: _popupLocation ?? widget.selectedLocation,
              address: _popupAddress,
              onRoute: () {
                final loc = _popupLocation ?? widget.selectedLocation;
                if (loc != null) _routeToLocation(loc);
              },
              onClose: () => setState(() {
                _popupLocation = null;
                _popupAddress = null;
              }),
            ),
          )
        else
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LocationBottomSheet(
              location: _popupLocation ?? widget.selectedLocation,
              address: _popupAddress,
              onNavigate: (loc) => _routeToLocation(loc),
              onClose: () => setState(() {
                _popupLocation = null;
                _popupAddress = null;
              }),
            ),
          ),
        // ── Floating search bar overlay ──
        Positioned(
          top: 12,
          left: searchPadding,
          right: isExpanded ? null : searchPadding,
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: searchBarMaxWidth),
              child: MapSearchBar(
                geocodingService: widget.geocodingService,
                onResultSelected: (result) {
                  widget.onLocationSelected?.call(result.lat, result.lon);
                },
                onMenuTap: widget.onMenuTap,
              ),
            ),
          ),
        ),
        // ── Map shimmer loading overlay ──
        if (!_mapReady || _shimmerFadeController.isAnimating)
          AnimatedBuilder(
            animation: _shimmerFadeAnimation,
            builder: (context, child) {
              return Opacity(
                opacity: 1.0 - _shimmerFadeAnimation.value,
                child: const IgnorePointer(child: MapShimmerOverlay()),
              );
            },
          ),
        // ── Location loading banner ──
        if (locationState.isLoading)
          const Positioned(
            top: 16,
            left: 0,
            right: 0,
            child: Center(
              child: LocationLoadingBanner(),
            ),
          ),
        // ── Location error banner ──
        if (locationState.error != null && !locationState.isLoading)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: _LocationErrorBanner(
              message: locationState.error!,
              onRetry: () {
                ref.read(locationProvider.notifier).determinePosition();
              },
            ),
          ),
        // ── Route directions sheet (shown when a route is active) ──
        if (hasRoute || routeState.isLoading)
          if (isExpanded)
            Positioned(
              right: 16,
              top: 80,
              bottom: 16,
              width: ResponsiveLayout.sidePanelWidth(context),
              child: RouteDirectionsSheet(
                expanded: true,
                onClose: () =>
                    ref.read(routeProvider.notifier).clearRoute(),
              ),
            )
          else
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: RouteDirectionsSheet(
                onClose: () =>
                    ref.read(routeProvider.notifier).clearRoute(),
              ),
            ),
        // ── Geofence adding-mode banner ──
        if (geofenceState.isAddingFence)
          Positioned(
            top: (measureState.isActive && measureState.points.length >= 2) ? 130 : 80,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Tap on the map to place a geofence',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Location error banner (inline to map_viewer)
// ─────────────────────────────────────────────────────────────────────────────

class _LocationErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LocationErrorBanner({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPermissionError = message.toLowerCase().contains('permission') ||
        message.toLowerCase().contains('denied');

    return Material(
      borderRadius: BorderRadius.circular(16),
      elevation: 4,
      shadowColor: theme.colorScheme.error.withValues(alpha: 0.3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.colorScheme.error.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Icon(
              isPermissionError ? Icons.location_disabled : Icons.error_outline,
              color: theme.colorScheme.error,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: onRetry,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Retry',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Location side card — used on expanded (tablet/desktop) layouts
// ─────────────────────────────────────────────────────────────────────────────

class _LocationSideCard extends StatelessWidget {
  final LatLng? location;
  final String? address;
  final VoidCallback? onClose;
  final VoidCallback? onRoute;

  const _LocationSideCard({
    required this.location,
    this.address,
    this.onClose,
    this.onRoute,
  });

  bool get _isAddressLoading => address == 'Loading address...';

  Future<void> _launchNavigation() async {
    if (location == null) return;
    final url =
        'https://www.google.com/maps/dir/?api=1&destination=${location!.latitude},${location!.longitude}';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (location == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final loc = location!;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          )),
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      child: Card(
        key: ValueKey(loc),
        elevation: 8,
        shadowColor: theme.shadowColor.withValues(alpha: 0.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.location_on,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Location Details',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onPressed: onClose,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Address
              Text(
                'ADDRESS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 6),
              if (_isAddressLoading)
                const AddressShimmer()
              else
                Text(
                  address ?? 'Unknown',
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              const SizedBox(height: 20),

              // Coordinates
              Text(
                'COORDINATES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _coordRow('Latitude', loc.latitude.toStringAsFixed(6), theme),
                    const SizedBox(height: 6),
                    Divider(
                      height: 1,
                      color: theme.dividerColor.withValues(alpha: 0.3),
                    ),
                    const SizedBox(height: 6),
                    _coordRow('Longitude', loc.longitude.toStringAsFixed(6), theme),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Actions
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.directions, size: 18),
                  label: const Text('Route Here'),
                  onPressed: onRoute,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.navigation_rounded, size: 18),
                  label: const Text('External Navigation'),
                  onPressed: _launchNavigation,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: const Text('Share'),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Share coming soon!')),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.bookmark_border_rounded, size: 16),
                      label: const Text('Save'),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Save coming soon!')),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coordRow(String label, String value, ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Compass widget — shows map rotation, tap to reset north
// ─────────────────────────────────────────────────────────────────────────────

class _MapCompass extends StatelessWidget {
  final double rotation;
  final VoidCallback onPressed;

  const _MapCompass({required this.rotation, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 4,
      shadowColor: Colors.black26,
      shape: const CircleBorder(),
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Transform.rotate(
              angle: -rotation * math.pi / 180,
              child: CustomPaint(
                size: const Size(22, 22),
                painter: _CompassPainter(
                  northColor: theme.colorScheme.error,
                  southColor: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  final Color northColor;
  final Color southColor;

  _CompassPainter({required this.northColor, required this.southColor});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // North half (pointing up)
    final northPath = Path()
      ..moveTo(cx, 0)
      ..lineTo(cx - size.width * 0.22, cy)
      ..lineTo(cx + size.width * 0.22, cy)
      ..close();
    canvas.drawPath(northPath, Paint()..color = northColor);

    // South half (pointing down)
    final southPath = Path()
      ..moveTo(cx, size.height)
      ..lineTo(cx - size.width * 0.22, cy)
      ..lineTo(cx + size.width * 0.22, cy)
      ..close();
    canvas.drawPath(southPath, Paint()..color = southColor);

    // Center dot
    canvas.drawCircle(
      Offset(cx, cy),
      2.5,
      Paint()..color = northColor,
    );
  }

  @override
  bool shouldRepaint(covariant _CompassPainter old) =>
      northColor != old.northColor || southColor != old.southColor;
}

// ─────────────────────────────────────────────────────────────────────────────
// Zoom +/− buttons
// ─────────────────────────────────────────────────────────────────────────────

class _MapZoomButtons extends StatelessWidget {
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  const _MapZoomButtons({required this.onZoomIn, required this.onZoomOut});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 4,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(12),
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _zoomBtn(Icons.add, onZoomIn, theme),
          SizedBox(
            width: 36,
            child: Divider(
              height: 1,
              color: theme.dividerColor.withValues(alpha: 0.3),
            ),
          ),
          _zoomBtn(Icons.remove, onZoomOut, theme),
        ],
      ),
    );
  }

  Widget _zoomBtn(IconData icon, VoidCallback onTap, ThemeData theme) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(icon, size: 20, color: theme.colorScheme.onSurface),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Layer picker — FAB that opens a popup menu to choose map tile layer
// ─────────────────────────────────────────────────────────────────────────────

class _MapLayerPicker extends StatelessWidget {
  final MapLayerType currentLayer;
  final bool isUsingMbtiles;
  final ValueChanged<MapLayerType> onLayerChanged;

  const _MapLayerPicker({
    required this.currentLayer,
    required this.isUsingMbtiles,
    required this.onLayerChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopupMenuButton<MapLayerType>(
      onSelected: (type) {
        if (isUsingMbtiles) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Layer switching disabled in offline mode.'),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }
        onLayerChanged(type);
      },
      offset: const Offset(-180, 0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      itemBuilder: (ctx) => MapLayerType.values.map((type) {
        final selected = type == currentLayer;
        return PopupMenuItem<MapLayerType>(
          value: type,
          child: Row(
            children: [
              Icon(
                type.icon,
                size: 20,
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  type.label,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    color: selected ? theme.colorScheme.primary : null,
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check_circle, color: theme.colorScheme.primary, size: 18),
            ],
          ),
        );
      }).toList(),
      child: Material(
        elevation: 4,
        shadowColor: Colors.black26,
        shape: const CircleBorder(),
        color: theme.colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(
            currentLayer.icon,
            size: 20,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

