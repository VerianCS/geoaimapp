import 'package:flutter/material.dart';

/// A reusable shimmer loading placeholder that mimics content shapes.
///
/// Use [ShimmerBox] for individual shimmer rectangles/circles,
/// and [MapShimmerOverlay] for the full-screen map loading state.
class ShimmerBox extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;
  final bool isCircle;

  const ShimmerBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 8.0,
    this.isCircle = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? Colors.grey.shade800
        : Colors.grey.shade300;
    final highlightColor = isDark
        ? Colors.grey.shade700
        : Colors.grey.shade100;

    return _ShimmerAnimated(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: baseColor,
          shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: isCircle ? null : BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}

/// Internal animated shimmer effect using a gradient sweep.
class _ShimmerAnimated extends StatefulWidget {
  final Widget child;
  final Color baseColor;
  final Color highlightColor;

  const _ShimmerAnimated({
    required this.child,
    required this.baseColor,
    required this.highlightColor,
  });

  @override
  State<_ShimmerAnimated> createState() => _ShimmerAnimatedState();
}

class _ShimmerAnimatedState extends State<_ShimmerAnimated>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              colors: [
                widget.baseColor,
                widget.highlightColor,
                widget.baseColor,
              ],
              stops: const [0.0, 0.5, 1.0],
              begin: const Alignment(-1.0, -0.3),
              end: const Alignment(2.0, 0.3),
              transform: _SlidingGradientTransform(_controller.value),
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Slides the gradient across the widget over time.
class _SlidingGradientTransform extends GradientTransform {
  final double slidePercent;

  const _SlidingGradientTransform(this.slidePercent);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * slidePercent, 0.0, 0.0);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Map-specific shimmer overlay
// ─────────────────────────────────────────────────────────────────────────────

/// A full-screen shimmer overlay that looks like a map loading.
/// Shows faux tile grid lines and placeholder UI elements.
class MapShimmerOverlay extends StatelessWidget {
  const MapShimmerOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? const Color(0xFF1E1E2C)
        : const Color(0xFFE8EAF0);
    final lineColor = isDark
        ? Colors.grey.shade800
        : Colors.grey.shade300;

    return Container(
      color: bgColor,
      child: Stack(
        children: [
          // Faux tile grid
          CustomPaint(
            painter: _TileGridPainter(lineColor: lineColor),
            size: Size.infinite,
          ),
          // Shimmer sweep over the whole surface
          const Positioned.fill(
            child: _FullSurfaceShimmer(),
          ),
          // Faux controls (bottom-right)
          Positioned(
            right: 16,
            bottom: 100,
            child: Column(
              children: [
                ShimmerBox(width: 40, height: 40, borderRadius: 20, isCircle: true),
                const SizedBox(height: 12),
                ShimmerBox(width: 40, height: 40, borderRadius: 20, isCircle: true),
              ],
            ),
          ),
          // Faux coordinate bar (bottom-left)
          const Positioned(
            bottom: 16,
            left: 16,
            child: ShimmerBox(width: 200, height: 28, borderRadius: 14),
          ),
          // Center loading indicator
          Center(
            child: _LoadingPulse(isDark: isDark),
          ),
        ],
      ),
    );
  }
}

/// Paints a subtle tile-grid pattern to hint at map structure.
class _TileGridPainter extends CustomPainter {
  final Color lineColor;

  _TileGridPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor.withValues(alpha: 0.4)
      ..strokeWidth = 0.5;

    const tileSize = 80.0;

    for (double x = 0; x < size.width; x += tileSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += tileSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TileGridPainter oldDelegate) =>
      lineColor != oldDelegate.lineColor;
}

/// A full-surface linear shimmer that sweeps horizontally.
class _FullSurfaceShimmer extends StatefulWidget {
  const _FullSurfaceShimmer();

  @override
  State<_FullSurfaceShimmer> createState() => _FullSurfaceShimmerState();
}

class _FullSurfaceShimmerState extends State<_FullSurfaceShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.transparent,
                (isDark ? Colors.white : Colors.white).withValues(alpha: 0.06),
                Colors.transparent,
              ],
              stops: const [0.0, 0.5, 1.0],
              begin: const Alignment(-1.0, -0.3),
              end: const Alignment(2.0, 0.3),
              transform: _SlidingGradientTransform(_controller.value),
            ),
          ),
        );
      },
    );
  }
}

/// A pulsing map-pin icon in the center while loading.
class _LoadingPulse extends StatefulWidget {
  final bool isDark;

  const _LoadingPulse({required this.isDark});

  @override
  State<_LoadingPulse> createState() => _LoadingPulseState();
}

class _LoadingPulseState extends State<_LoadingPulse>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _opacityAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacityAnimation.value,
          child: Transform.scale(
            scale: _scaleAnimation.value,
            child: child,
          ),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.map_outlined,
            size: 48,
            color: widget.isDark ? Colors.white38 : Colors.black26,
          ),
          const SizedBox(height: 8),
          Text(
            'Loading map...',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: widget.isDark ? Colors.white38 : Colors.black38,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Location-specific loading indicator
// ─────────────────────────────────────────────────────────────────────────────

/// An overlay banner that shows when GPS location is being acquired.
class LocationLoadingBanner extends StatefulWidget {
  final String message;

  const LocationLoadingBanner({
    super.key,
    this.message = 'Acquiring GPS location...',
  });

  @override
  State<LocationLoadingBanner> createState() => _LocationLoadingBannerState();
}

class _LocationLoadingBannerState extends State<LocationLoadingBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(
                  alpha: 0.15 + (_controller.value * 0.1),
                ),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                widget.message,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Address shimmer placeholder (for popup)
// ─────────────────────────────────────────────────────────────────────────────

/// Shimmer placeholder for address text while reverse-geocoding.
class AddressShimmer extends StatelessWidget {
  const AddressShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ShimmerBox(width: 220, height: 14, borderRadius: 4),
        const SizedBox(height: 6),
        ShimmerBox(width: 160, height: 14, borderRadius: 4),
        const SizedBox(height: 6),
        ShimmerBox(width: 100, height: 14, borderRadius: 4),
      ],
    );
  }
}
