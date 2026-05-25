import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/geocoding_service.dart';
import '../models/location_result.dart';
import '../providers/search_history_provider.dart';
import '../providers/map_layer_provider.dart';
import '../providers/service_providers.dart';

class SearchDrawer extends ConsumerStatefulWidget {
  final GeocodingService geocodingService;
  final bool isUsingMbtiles;
  final Function(double lat, double lon) onLocationSelected;
  final VoidCallback onPickMbtiles;
  final VoidCallback onCloseMbtiles;
  final Widget? themeToggle;
  /// When true, renders as a plain surface without the Drawer wrapper
  /// (for persistent side-panel mode on wide screens).
  final bool isEmbedded;

  const SearchDrawer({
    super.key,
    required this.geocodingService,
    required this.isUsingMbtiles,
    required this.onLocationSelected,
    required this.onPickMbtiles,
    required this.onCloseMbtiles,
    this.themeToggle,
    this.isEmbedded = false,
  });

  @override
  ConsumerState<SearchDrawer> createState() => _SearchDrawerState();
}

class _SearchDrawerState extends ConsumerState<SearchDrawer> {
  final TextEditingController _searchController = TextEditingController();
  List<LocationResult> _results = [];
  bool _isLoading = false;

  Future<void> _handleSearch(String query) async {
    if (query.isEmpty) return;
    setState(() => _isLoading = true);
    
    ref.read(searchHistoryProvider.notifier).addQuery(query);

    try {
      final results = await widget.geocodingService.search(query);
      setState(() => _results = results);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = ref.watch(searchHistoryProvider);

    final body = Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primaryContainer,
                  theme.colorScheme.surface,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.explore_outlined, size: 56, color: theme.colorScheme.primary)
                      .animate()
                      .scale(duration: 600.ms, curve: Curves.easeOutBack)
                      .rotate(begin: -0.1, end: 0, duration: 800.ms),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'GeoAim Explorer',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ).animate().fadeIn(delay: 200.ms).moveY(begin: 10, end: 0),
                      if (widget.themeToggle != null) ...[
                        const SizedBox(width: 12),
                        widget.themeToggle!,
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search for a place...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _isLoading
                    ? const Padding(
                        padding: EdgeInsets.all(12.0),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _results = []);
                        },
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              ),
              onSubmitted: _handleSearch,
            ),
          ).animate().fadeIn(delay: 300.ms).slideX(begin: -0.1, end: 0),
          
          _buildModeSwitcher(theme),
          _buildLayerSwitcher(theme),
          _buildCacheManagement(theme),
          const Divider(),

          Expanded(
            child: _results.isNotEmpty
                ? _buildResultsList(theme)
                : _buildHistorySection(theme, history),
          ),
        ],
      );

    if (widget.isEmbedded) {
      return Material(
        color: theme.colorScheme.surface,
        child: body,
      );
    }
    return Drawer(child: body);
  }

  Widget _buildModeSwitcher(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const SizedBox(width: 12),
          Icon(
            widget.isUsingMbtiles ? Icons.offline_pin : Icons.online_prediction,
            color: widget.isUsingMbtiles ? Colors.orange : Colors.blue,
          ).animate(target: widget.isUsingMbtiles ? 1 : 0)
           .shake(duration: 500.ms),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              widget.isUsingMbtiles ? 'Offline Mode' : 'Online Mode',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          widget.isUsingMbtiles
              ? IconButton(
                  onPressed: widget.onCloseMbtiles,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Reset to Online',
                )
              : ElevatedButton(
                  onPressed: widget.onPickMbtiles,
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Load MBTiles'),
                ),
        ],
      ),
    );
  }

  Widget _buildLayerSwitcher(ThemeData theme) {
    final mapLayer = ref.watch(mapLayerProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Map Layer', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ToggleButtons(
              isSelected: MapLayerType.values.map((type) => type == mapLayer).toList(),
              onPressed: (index) {
                if (widget.isUsingMbtiles) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Layer switching is disabled in offline mode.'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                  return;
                }
                ref.read(mapLayerProvider.notifier).state = MapLayerType.values[index];
              },
              borderRadius: BorderRadius.circular(8),
              children: MapLayerType.values.map((type) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(type.icon, size: 14),
                      const SizedBox(width: 4),
                      Text(type.label, style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCacheManagement(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.storage_rounded, size: 18,
              color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Offline Tile Cache',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await ref.read(tileCacheServiceProvider).clearCache();
              messenger.showSnackBar(
                const SnackBar(content: Text('Tile cache cleared')),
              );
            },
            child: Text('Clear',
                style: TextStyle(fontSize: 12, color: theme.colorScheme.error)),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsList(ThemeData theme) {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        return ListTile(
          leading: const CircleAvatar(
            backgroundColor: Colors.transparent,
            child: Icon(Icons.location_on, color: Colors.red),
          ),
          title: Text(item.displayName, style: const TextStyle(fontSize: 14)),
          subtitle: Text(
            '${item.lat.toStringAsFixed(4)}, ${item.lon.toStringAsFixed(4)}',
            style: TextStyle(color: theme.colorScheme.secondary, fontSize: 12),
          ),
          onTap: () => widget.onLocationSelected(item.lat, item.lon),
        ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.05);
      },
    );
  }

  Widget _buildHistorySection(ThemeData theme, List<String> history) {
    if (history.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 48, color: theme.disabledColor),
            const SizedBox(height: 12),
            Text('No search history', style: TextStyle(color: theme.disabledColor)),
          ],
        ),
      ).animate().fadeIn();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Recent Searches', style: theme.textTheme.titleSmall),
              TextButton(
                onPressed: () => ref.read(searchHistoryProvider.notifier).clearHistory(),
                child: const Text('Clear'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: history.length,
            itemBuilder: (context, index) {
              final query = history[index];
              return ListTile(
                leading: const Icon(Icons.history, size: 20),
                title: Text(query, style: const TextStyle(fontSize: 14)),
                trailing: const Icon(Icons.north_west, size: 16),
                onTap: () {
                  _searchController.text = query;
                  _handleSearch(query);
                },
              ).animate().fadeIn(delay: (index * 30).ms);
            },
          ),
        ),
      ],
    );
  }
}
