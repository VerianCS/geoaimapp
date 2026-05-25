import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onFinish;

  const SplashScreen({super.key, required this.onFinish});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AnimationController _progressController;
  late final AnimationController _exitController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..forward();

    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    // Trigger exit after progress completes
    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            _exitController.forward().then((_) {
              if (mounted) widget.onFinish();
            });
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _progressController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final size = MediaQuery.sizeOf(context);

    return AnimatedBuilder(
      animation: _exitController,
      builder: (context, child) {
        final exitValue = Curves.easeInCubic.transform(_exitController.value);
        return Opacity(
          opacity: 1.0 - exitValue,
          child: Transform.scale(
            scale: 1.0 + (exitValue * 0.1),
            child: child,
          ),
        );
      },
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      const Color(0xFF0D1B2A),
                      const Color(0xFF1B2838),
                      const Color(0xFF0D1B2A),
                    ]
                  : [
                      primary.withValues(alpha: 0.05),
                      Colors.white,
                      primary.withValues(alpha: 0.08),
                    ],
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // ── Subtle animated grid lines ──
              ..._buildGridLines(size, primary, isDark),

              // ── Pulsing rings behind logo ──
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, _) {
                  final pulse = Curves.easeInOut.transform(_pulseController.value);
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      _buildRing(primary, 180 + (pulse * 20), 0.06 + (pulse * 0.03)),
                      _buildRing(primary, 130 + (pulse * 15), 0.08 + (pulse * 0.04)),
                    ],
                  );
                },
              ),

              // ── Main content ──
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Animated map pin icon
                  _LogoWidget(primary: primary)
                      .animate()
                      .fadeIn(duration: 600.ms, curve: Curves.easeOut)
                      .scale(
                        begin: const Offset(0.3, 0.3),
                        end: const Offset(1.0, 1.0),
                        duration: 800.ms,
                        curve: Curves.easeOutBack,
                      )
                      .slideY(begin: -0.3, end: 0, duration: 800.ms, curve: Curves.easeOutBack),

                  const SizedBox(height: 32),

                  // App name + tagline
                  Text(
                    'GeoAim',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: isDark ? Colors.white : primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 6.0,
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 400.ms, duration: 600.ms)
                      .slideY(begin: 0.3, end: 0, delay: 400.ms, duration: 600.ms, curve: Curves.easeOut),

                  const SizedBox(height: 8),

                  Text(
                    'Precision mapping, anywhere.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: (isDark ? Colors.white : primary).withValues(alpha: 0.6),
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w300,
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 700.ms, duration: 600.ms)
                      .slideY(begin: 0.3, end: 0, delay: 700.ms, duration: 500.ms, curve: Curves.easeOut),

                  const SizedBox(height: 48),

                  // Progress indicator
                  SizedBox(
                    width: 200,
                    child: AnimatedBuilder(
                      animation: _progressController,
                      builder: (context, _) {
                        final progress = Curves.easeInOut.transform(_progressController.value);
                        return Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 3,
                                backgroundColor: primary.withValues(alpha: 0.12),
                                valueColor: AlwaysStoppedAnimation(primary.withValues(alpha: 0.8)),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _progressLabel(progress),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: (isDark ? Colors.white : primary).withValues(alpha: 0.45),
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 1000.ms, duration: 500.ms),
                ],
              ),

              // ── Bottom branding ──
              Positioned(
                bottom: 48,
                child: Text(
                  'v1.0',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: (isDark ? Colors.white : primary).withValues(alpha: 0.3),
                    letterSpacing: 1.0,
                  ),
                )
                    .animate()
                    .fadeIn(delay: 1200.ms, duration: 500.ms),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRing(Color color, double diameter, double opacity) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: opacity),
          width: 1.5,
        ),
      ),
    );
  }

  List<Widget> _buildGridLines(Size size, Color primary, bool isDark) {
    final lineColor = primary.withValues(alpha: isDark ? 0.04 : 0.06);
    const spacing = 60.0;
    final List<Widget> lines = [];

    for (double x = 0; x < size.width; x += spacing) {
      lines.add(
        Positioned(
          left: x,
          top: 0,
          bottom: 0,
          child: Container(width: 0.5, color: lineColor),
        )
            .animate()
            .fadeIn(
              delay: Duration(milliseconds: (200 + (x / spacing * 30)).toInt()),
              duration: 800.ms,
            ),
      );
    }
    for (double y = 0; y < size.height; y += spacing) {
      lines.add(
        Positioned(
          top: y,
          left: 0,
          right: 0,
          child: Container(height: 0.5, color: lineColor),
        )
            .animate()
            .fadeIn(
              delay: Duration(milliseconds: (200 + (y / spacing * 30)).toInt()),
              duration: 800.ms,
            ),
      );
    }
    return lines;
  }

  String _progressLabel(double progress) {
    if (progress < 0.3) return 'Loading map tiles...';
    if (progress < 0.6) return 'Preparing layers...';
    if (progress < 0.9) return 'Initializing GPS...';
    return 'Ready';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Custom map pin logo
// ─────────────────────────────────────────────────────────────────────────────

class _LogoWidget extends StatelessWidget {
  final Color primary;
  const _LogoWidget({required this.primary});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      height: 100,
      child: CustomPaint(painter: _MapPinPainter(color: primary)),
    );
  }
}

class _MapPinPainter extends CustomPainter {
  final Color color;
  _MapPinPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.38;
    final r = size.width * 0.28;

    // Drop shadow
    final shadowPaint = Paint()
      ..color = color.withValues(alpha: 0.2)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(Offset(cx, cy + 4), r + 2, shadowPaint);

    // Pin body path
    final pinPath = Path();
    pinPath.moveTo(cx, size.height * 0.85);
    pinPath.quadraticBezierTo(cx - r * 1.6, cy + r * 0.5, cx - r, cy);
    pinPath.arcTo(
      Rect.fromCircle(center: Offset(cx, cy), radius: r),
      math.pi,
      -2 * math.pi,
      false,
    );
    pinPath.quadraticBezierTo(cx + r * 1.6, cy + r * 0.5, cx, size.height * 0.85);
    pinPath.close();

    // Gradient fill
    final gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color.lerp(color, Colors.white, 0.25)!,
        color,
        Color.lerp(color, Colors.black, 0.2)!,
      ],
    );
    final pinPaint = Paint()
      ..shader = gradient.createShader(
        Rect.fromLTWH(0, 0, size.width, size.height),
      );
    canvas.drawPath(pinPath, pinPaint);

    // Inner circle (white)
    final innerPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(cx, cy), r * 0.52, innerPaint);

    // Crosshair
    final crossPaint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final cr = r * 0.3;
    canvas.drawLine(Offset(cx - cr, cy), Offset(cx + cr, cy), crossPaint);
    canvas.drawLine(Offset(cx, cy - cr), Offset(cx, cy + cr), crossPaint);

    // Tiny dot at center
    canvas.drawCircle(Offset(cx, cy), 2.5, Paint()..color = color);

    // Bottom ellipse shadow
    final ovalPaint = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.92),
        width: r * 1.2,
        height: r * 0.25,
      ),
      ovalPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MapPinPainter old) => old.color != color;
}
