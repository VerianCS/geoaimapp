import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'shimmer_loading.dart';

/// An animated bottom sheet that slides up from the bottom to display
/// location details, coordinates, and action buttons.
///
/// Supports three states:
/// - **Hidden** — fully off-screen
/// - **Peek** — compact bar showing location name
/// - **Expanded** — full details with address, coords, and actions
class LocationBottomSheet extends StatefulWidget {
  final LatLng? location;
  final String? address;
  final VoidCallback? onClose;
  final void Function(LatLng)? onNavigate;

  const LocationBottomSheet({
    super.key,
    required this.location,
    this.address,
    this.onClose,
    this.onNavigate,
  });

  @override
  State<LocationBottomSheet> createState() => _LocationBottomSheetState();
}

class _LocationBottomSheetState extends State<LocationBottomSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ));
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
    );
  }

  @override
  void didUpdateWidget(covariant LocationBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.location != null && oldWidget.location == null) {
      // New location — slide in
      _isExpanded = false;
      _controller.forward();
    } else if (widget.location == null && oldWidget.location != null) {
      // Cleared — slide out
      _controller.reverse();
    } else if (widget.location != null &&
        oldWidget.location != null &&
        widget.location != oldWidget.location) {
      // Different location — quick reset
      _isExpanded = false;
      _controller.reverse().then((_) {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _launchNavigation() async {
    if (widget.location == null) return;
    final url =
        'https://www.google.com/maps/dir/?api=1&destination=${widget.location!.latitude},${widget.location!.longitude}';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _toggleExpanded() {
    setState(() => _isExpanded = !_isExpanded);
  }

  bool get _isAddressLoading => widget.address == 'Loading address...';

  @override
  Widget build(BuildContext context) {
    if (widget.location == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final loc = widget.location!;

    return SlideTransition(
      position: _slideAnimation,
      child: GestureDetector(
        onVerticalDragUpdate: (details) {
          if (details.primaryDelta != null) {
            if (details.primaryDelta! < -8) {
              setState(() => _isExpanded = true);
            } else if (details.primaryDelta! > 8) {
              if (_isExpanded) {
                setState(() => _isExpanded = false);
              } else {
                widget.onClose?.call();
              }
            }
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [
              BoxShadow(
                color: (isDark ? Colors.black : Colors.black).withValues(alpha: 0.15),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              GestureDetector(
                onTap: _toggleExpanded,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: _isExpanded ? 48 : 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
              // Compact header — always visible
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.location_on,
                        color: theme.colorScheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_isAddressLoading)
                            const ShimmerBox(width: 180, height: 14, borderRadius: 4)
                          else
                            Text(
                              _shortAddress,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Text(
                            '${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontFamily: 'monospace',
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Quick actions
                    IconButton(
                      icon: Icon(
                        Icons.directions,
                        color: theme.colorScheme.primary,
                      ),
                      onPressed: () {
                        if (widget.onNavigate != null) {
                          widget.onNavigate!(loc);
                        }
                      },
                      tooltip: 'Route here',
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      onPressed: widget.onClose,
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              // Expanded details — animated
              AnimatedCrossFade(
                firstChild: const SizedBox(height: 12),
                secondChild: FadeTransition(
                  opacity: _fadeAnimation,
                  child: _buildExpandedContent(theme, loc),
                ),
                crossFadeState: _isExpanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 300),
                sizeCurve: Curves.easeOutCubic,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _shortAddress {
    if (widget.address == null || widget.address == 'Loading address...') {
      return 'Location';
    }
    if (widget.address == 'Address not found' ||
        widget.address == 'Error fetching address') {
      return widget.address!;
    }
    // Return first meaningful part (e.g. street name)
    final parts = widget.address!.split(',');
    if (parts.length >= 2) {
      return '${parts[0].trim()}, ${parts[1].trim()}';
    }
    return parts.first.trim();
  }

  Widget _buildExpandedContent(ThemeData theme, LatLng loc) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 16),
          // Full address
          if (_isAddressLoading) ...[
            const AddressShimmer(),
          ] else if (widget.address != null) ...[
            Text(
              'Address',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.address!,
              style: const TextStyle(fontSize: 14),
            ),
          ],
          const SizedBox(height: 12),
          // Coordinates section
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _CoordColumn(
                    label: 'Latitude',
                    value: loc.latitude.toStringAsFixed(6),
                    theme: theme,
                  ),
                ),
                Container(
                  width: 1,
                  height: 30,
                  color: theme.dividerColor.withValues(alpha: 0.3),
                ),
                Expanded(
                  child: _CoordColumn(
                    label: 'Longitude',
                    value: loc.longitude.toStringAsFixed(6),
                    theme: theme,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Action buttons row
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.directions,
                  label: 'Route',
                  color: theme.colorScheme.primary,
                  onTap: () {
                    if (widget.onNavigate != null) {
                      widget.onNavigate!(loc);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.navigation_rounded,
                  label: 'Navigate',
                  color: theme.colorScheme.secondary,
                  onTap: _launchNavigation,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.share_rounded,
                  label: 'Share',
                  color: theme.colorScheme.tertiary,
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Share coming soon!')),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Small helper widgets
// ─────────────────────────────────────────────────────────────────────────────

class _CoordColumn extends StatelessWidget {
  final String label;
  final String value;
  final ThemeData theme;

  const _CoordColumn({
    required this.label,
    required this.value,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 2),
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

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
