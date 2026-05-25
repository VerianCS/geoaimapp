import 'dart:math' as math;
import 'package:flutter/material.dart';

/// An animated, eye-catching toggle switch for dark/light theme switching.
///
/// Features a sliding thumb with sun/moon icons, color transitions,
/// and decorative star/cloud particles that fade in/out.
class ThemeToggleSwitch extends StatefulWidget {
  const ThemeToggleSwitch({
    super.key,
    required this.isDarkMode,
    required this.onToggle,
  });

  final bool isDarkMode;
  final VoidCallback onToggle;

  @override
  State<ThemeToggleSwitch> createState() => _ThemeToggleSwitchState();
}

class _ThemeToggleSwitchState extends State<ThemeToggleSwitch>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _slideAnimation;
  late Animation<double> _iconRotation;
  late Animation<Color?> _trackColorAnimation;
  late Animation<Color?> _thumbColorAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _slideAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );

    _iconRotation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOutBack,
      ),
    );

    _trackColorAnimation = ColorTween(
      begin: const Color(0xFF87CEEB), // Sky blue (light mode track)
      end: const Color(0xFF1A1A2E),   // Deep navy  (dark mode track)
    ).animate(_slideAnimation);

    _thumbColorAnimation = ColorTween(
      begin: const Color(0xFFFDB813), // Warm sun yellow
      end: const Color(0xFFF0F0F0),   // Soft moon white
    ).animate(_slideAnimation);

    // Jump to correct position without animating on first build
    if (widget.isDarkMode) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant ThemeToggleSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isDarkMode != oldWidget.isDarkMode) {
      if (widget.isDarkMode) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double trackWidth = 60.0;
    const double trackHeight = 30.0;
    const double thumbSize = 24.0;
    const double padding = 3.0;

    return GestureDetector(
      onTap: widget.onToggle,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final slideValue = _slideAnimation.value;
          final trackColor = _trackColorAnimation.value!;
          final thumbColor = _thumbColorAnimation.value!;

          return Container(
            width: trackWidth,
            height: trackHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(trackHeight / 2),
              color: trackColor,
              boxShadow: [
                BoxShadow(
                  color: trackColor.withValues(alpha: 0.4),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Stack(
              children: [
                // ── Stars (visible in dark mode) ──
                ..._buildStars(slideValue, trackWidth, trackHeight),

                // ── Clouds (visible in light mode) ──
                ..._buildClouds(1.0 - slideValue, trackWidth, trackHeight),

                // ── Sliding Thumb ──
                Positioned(
                  left: padding +
                      slideValue *
                          (trackWidth - thumbSize - padding * 2),
                  top: (trackHeight - thumbSize) / 2,
                  child: Container(
                    width: thumbSize,
                    height: thumbSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: thumbColor,
                      boxShadow: [
                        BoxShadow(
                          color: thumbColor.withValues(alpha: 0.6),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Transform.rotate(
                        angle: _iconRotation.value * math.pi,
                        child: Icon(
                          slideValue < 0.5
                              ? Icons.wb_sunny_rounded
                              : Icons.nightlight_round,
                          size: 16,
                          color: slideValue < 0.5
                              ? const Color(0xFFFF8C00) // Dark-orange sun rays
                              : const Color(0xFF5C5C7A), // Muted crescent colour
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // Tiny decorative "stars" that twinkle into view when dark mode slides in.
  List<Widget> _buildStars(
      double darkProgress, double trackW, double trackH) {
    final opacity = (darkProgress * 2.0 - 0.5).clamp(0.0, 1.0);
    if (opacity <= 0.0) return [];

    const starPositions = [
      Offset(0.18, 0.25),
      Offset(0.35, 0.65),
      Offset(0.12, 0.70),
      Offset(0.40, 0.30),
    ];

    return starPositions.map((pos) {
      return Positioned(
        left: pos.dx * trackW,
        top: pos.dy * trackH,
        child: Opacity(
          opacity: opacity,
          child: const Icon(
            Icons.star_rounded,
            size: 6,
            color: Colors.white70,
          ),
        ),
      );
    }).toList();
  }

  // Small cloud shapes visible in light mode.
  List<Widget> _buildClouds(
      double lightProgress, double trackW, double trackH) {
    final opacity = (lightProgress * 2.0 - 0.5).clamp(0.0, 1.0);
    if (opacity <= 0.0) return [];

    const cloudPositions = [
      Offset(0.58, 0.22),
      Offset(0.75, 0.55),
    ];

    return cloudPositions.map((pos) {
      return Positioned(
        left: pos.dx * trackW,
        top: pos.dy * trackH,
        child: Opacity(
          opacity: opacity,
          child: const Icon(
            Icons.cloud_rounded,
            size: 10,
            color: Colors.white54,
          ),
        ),
      );
    }).toList();
  }
}
