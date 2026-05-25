import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/route_provider.dart';
import '../services/routing_service.dart';

/// A bottom sheet / side card that displays turn-by-turn directions, ETA,
/// and route distance. Works in both compact (bottom sheet) and expanded
/// (side card) layouts.
class RouteDirectionsSheet extends ConsumerStatefulWidget {
  /// If true, renders as a full-height Card suitable for a side panel.
  final bool expanded;
  final VoidCallback? onClose;

  const RouteDirectionsSheet({
    super.key,
    this.expanded = false,
    this.onClose,
  });

  @override
  ConsumerState<RouteDirectionsSheet> createState() =>
      _RouteDirectionsSheetState();
}

class _RouteDirectionsSheetState extends ConsumerState<RouteDirectionsSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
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
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final routeState = ref.watch(routeProvider);

    // Drive animation based on route presence.
    if (routeState.hasRoute || routeState.isLoading) {
      if (!_controller.isCompleted && !_controller.isAnimating) {
        _controller.forward();
      }
    } else {
      if (_controller.isCompleted || _controller.isAnimating) {
        _controller.reverse();
      }
      return const SizedBox.shrink();
    }

    // Expanded (side card) layout.
    if (widget.expanded) {
      return _buildCard(context, routeState);
    }

    // Compact (bottom sheet) layout.
    return SlideTransition(
      position: _slideAnimation,
      child: _buildCard(context, routeState),
    );
  }

  Widget _buildCard(BuildContext context, RouteState routeState) {
    final theme = Theme.of(context);

    return Material(
      elevation: 8,
      shadowColor: Colors.black26,
      borderRadius: widget.expanded
          ? BorderRadius.circular(20)
          : const BorderRadius.vertical(top: Radius.circular(20)),
      color: theme.colorScheme.surface,
      child: Column(
        mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
        children: [
          // Header
          _buildHeader(theme, routeState),
          if (routeState.isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (routeState.error != null)
            _buildError(theme, routeState.error!)
          else if (routeState.route != null)
            widget.expanded
                ? Expanded(child: _buildStepsList(theme, routeState))
                : AnimatedCrossFade(
                    firstChild: const SizedBox(height: 8),
                    secondChild: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.45,
                      ),
                      child: _buildStepsList(theme, routeState),
                    ),
                    crossFadeState: _isExpanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    duration: const Duration(milliseconds: 300),
                    sizeCurve: Curves.easeOutCubic,
                  ),
        ],
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, RouteState routeState) {
    final route = routeState.route;
    return GestureDetector(
      onTap: () => setState(() => _isExpanded = !_isExpanded),
      onVerticalDragUpdate: widget.expanded
          ? null
          : (d) {
              if (d.primaryDelta != null) {
                if (d.primaryDelta! < -8) setState(() => _isExpanded = true);
                if (d.primaryDelta! > 8) {
                  if (_isExpanded) {
                    setState(() => _isExpanded = false);
                  } else {
                    ref.read(routeProvider.notifier).clearRoute();
                  }
                }
              }
            },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          children: [
            if (!widget.expanded)
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.directions, color: theme.colorScheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (route != null) ...[
                        Text(
                          '${route.distanceText}  ·  ${route.durationText}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          route.summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ] else ...[
                        Text(
                          routeState.isLoading
                              ? 'Calculating route…'
                              : 'Directions',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded,
                      color: theme.colorScheme.onSurfaceVariant),
                  onPressed: () {
                    ref.read(routeProvider.notifier).clearRoute();
                    widget.onClose?.call();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(ThemeData theme, String error) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: theme.colorScheme.error),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              error,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepsList(ThemeData theme, RouteState routeState) {
    final steps = routeState.route!.steps;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
      shrinkWrap: !widget.expanded,
      physics: widget.expanded
          ? const AlwaysScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      itemCount: steps.length,
      separatorBuilder: (context, i) => Divider(
        height: 1,
        indent: 60,
        color: theme.dividerColor.withValues(alpha: 0.2),
      ),
      itemBuilder: (context, index) {
        final step = steps[index];
        final isActive = index == routeState.activeStepIndex;
        return _StepTile(
          step: step,
          index: index,
          isActive: isActive,
          onTap: () {
            ref.read(routeProvider.notifier).setActiveStep(index);
          },
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Single step tile
// ─────────────────────────────────────────────────────────────────────────────

class _StepTile extends StatelessWidget {
  final RouteStep step;
  final int index;
  final bool isActive;
  final VoidCallback onTap;

  const _StepTile({
    required this.step,
    required this.index,
    required this.isActive,
    required this.onTap,
  });

  IconData get _icon {
    switch (step.maneuverType) {
      case 'depart':
        return Icons.trip_origin;
      case 'arrive':
        return Icons.flag_rounded;
      case 'turn':
        return _turnIcon;
      case 'fork':
        return step.maneuverModifier.contains('left')
            ? Icons.fork_left
            : Icons.fork_right;
      case 'roundabout':
      case 'rotary':
        return Icons.roundabout_left;
      case 'merge':
        return Icons.merge;
      default:
        return Icons.straight;
    }
  }

  IconData get _turnIcon {
    switch (step.maneuverModifier) {
      case 'left':
      case 'sharp left':
        return Icons.turn_left;
      case 'slight left':
        return Icons.turn_slight_left;
      case 'right':
      case 'sharp right':
        return Icons.turn_right;
      case 'slight right':
        return Icons.turn_slight_right;
      case 'uturn':
        return Icons.u_turn_left;
      default:
        return Icons.straight;
    }
  }

  String get _distanceText {
    if (step.distanceM < 1000) return '${step.distanceM.round()} m';
    return '${(step.distanceM / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        color: isActive
            ? theme.colorScheme.primaryContainer.withValues(alpha: 0.3)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isActive
                    ? theme.colorScheme.primary
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _icon,
                size: 18,
                color: isActive
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.instruction,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          isActive ? FontWeight.bold : FontWeight.normal,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  if (step.distanceM > 0)
                    Text(
                      _distanceText,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
