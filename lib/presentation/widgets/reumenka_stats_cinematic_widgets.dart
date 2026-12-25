import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';

enum StoryMotifStyle {
  auroraRibbons,
  vinylOrbit,
  waveformGrid,
  prismBeams,
  spotlightRings,
  contours,
}

class StoryBackdropCanvas extends StatelessWidget {
  final List<Color> palette;
  final StoryMotifStyle motif;
  final Animation<double> animation;
  final Widget child;

  const StoryBackdropCanvas({
    super.key,
    required this.palette,
    required this.motif,
    required this.animation,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeInOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              return CustomPaint(
                painter: _IridescentFluidPainter(
                  progress: animation.value,
                  motif: motif,
                ),
              );
            },
          ),
          child,
        ],
      ),
    );
  }
}

class _IridescentFluidPainter extends CustomPainter {
  final double progress;
  final StoryMotifStyle motif;

  const _IridescentFluidPainter({
    required this.progress,
    required this.motif,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final angle = progress * math.pi * 2;

    // 1. Organic breathing thermal ambient orbs
    final orb1 = Offset(
      size.width * (0.20 + 0.18 * math.cos(angle)),
      size.height * (0.18 + 0.09 * math.sin(angle * 0.8)),
    );
    final orb2 = Offset(
      size.width * (0.82 + 0.14 * math.sin(angle)),
      size.height * (0.78 + 0.11 * math.cos(angle * 1.1)),
    );

    canvas.drawCircle(
      orb1,
      size.width * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: orb1, radius: size.width * 0.62)),
    );

    canvas.drawCircle(
      orb2,
      size.width * 0.65,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppTheme.accentCyan.withValues(alpha: 0.18),
            AppTheme.accentCyan.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: orb2, radius: size.width * 0.65)),
    );

    // 2. Motif-specific fluid vector lines
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.085)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    switch (motif) {
      case StoryMotifStyle.auroraRibbons:
        for (int i = 0; i < 4; i++) {
          final path = Path();
          final yBase = size.height * (0.18 + i * 0.21);
          path.moveTo(-20, yBase);
          path.cubicTo(
            size.width * 0.35,
            yBase + 46 * math.sin(angle + i),
            size.width * 0.70,
            yBase - 46 * math.cos(angle + i),
            size.width + 20,
            yBase + 15,
          );
          canvas.drawPath(path, linePaint);
        }
        break;
      case StoryMotifStyle.vinylOrbit:
      case StoryMotifStyle.spotlightRings:
        final center = Offset(size.width * 0.5, size.height * 0.44);
        for (int i = 1; i <= 5; i++) {
          final radius = size.width * (0.17 * i) + 7 * math.sin(angle + i);
          canvas.drawCircle(center, radius, linePaint);
        }
        break;
      case StoryMotifStyle.waveformGrid:
        for (int i = 0; i < 6; i++) {
          final y = size.height * (0.14 + i * 0.14);
          final p = Path()..moveTo(0, y);
          for (double x = 0; x <= size.width; x += 24) {
            final dy = 14 * math.sin((x / 50) + angle + i);
            p.lineTo(x, y + dy);
          }
          canvas.drawPath(p, linePaint);
        }
        break;
      case StoryMotifStyle.prismBeams:
        for (int i = -2; i <= 4; i++) {
          final shift = 28 * math.sin(angle + i);
          canvas.drawLine(
            Offset(size.width * (0.2 * i) + shift, 0),
            Offset(size.width * (0.2 * i + 0.45) - shift, size.height),
            linePaint,
          );
        }
        break;
      case StoryMotifStyle.contours:
        for (int i = 0; i < 5; i++) {
          final rect = Rect.fromCenter(
            center: Offset(
              size.width * (0.5 + 0.04 * math.sin(angle)),
              size.height * 0.5,
            ),
            width: size.width * (0.44 + i * 0.22),
            height: size.height * (0.28 + i * 0.15),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(56)),
            linePaint,
          );
        }
        break;
    }

    // 3. Fine film-grain / bokeh sparkles
    final sparklePaint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 18; i++) {
      final seedX = ((i * 67) % 100) / 100.0;
      final baseY = ((i * 43) % 100) / 100.0;
      final y = (baseY - progress + (i * 0.06)) % 1.0;
      final x = seedX + 0.02 * math.sin(angle + i);
      final alpha = 0.08 + 0.18 * (0.5 + 0.5 * math.sin(angle * 2 + i));
      sparklePaint.color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(x * size.width, y * size.height),
        1.1 + (i % 3) * 0.55,
        sparklePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _IridescentFluidPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.motif != motif;
}

class StoryGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? rimColor;

  const StoryGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.rimColor,
  });

  @override
  Widget build(BuildContext context) {
    final rim = rimColor ?? AppTheme.accentCyan;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark.withValues(alpha: 0.80),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: rim.withValues(alpha: 0.42),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: rim.withValues(alpha: 0.15),
            blurRadius: 26,
            spreadRadius: 1,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class Tilt3DCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const Tilt3DCard({
    super.key,
    required this.child,
    this.onTap,
  });

  @override
  State<Tilt3DCard> createState() => _Tilt3DCardState();
}

class _Tilt3DCardState extends State<Tilt3DCard> {
  double _rotX = 0;
  double _rotY = 0;

  void _updateTilt(Offset localPos, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final dx = ((localPos.dx / size.width) - 0.5) * 2.0;
    final dy = ((localPos.dy / size.height) - 0.5) * 2.0;
    setState(() {
      _rotY = dx.clamp(-1.0, 1.0) * 0.14;
      _rotX = -dy.clamp(-1.0, 1.0) * 0.14;
    });
  }

  void _resetTilt() {
    setState(() {
      _rotX = 0;
      _rotY = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerMove: (event) {
        final box = context.findRenderObject() as RenderBox?;
        if (box != null) {
          _updateTilt(event.localPosition, box.size);
        }
      },
      onPointerUp: (_) => _resetTilt(),
      onPointerCancel: (_) => _resetTilt(),
      child: GestureDetector(
        onTap: widget.onTap,
        child: TweenAnimationBuilder<Offset>(
          tween: Tween(begin: Offset.zero, end: Offset(_rotX, _rotY)),
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          builder: (context, rot, child) {
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0014)
                ..rotateX(rot.dx)
                ..rotateY(rot.dy),
              child: child,
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}

class Flip3DCard extends StatefulWidget {
  final bool isFlipped;
  final Widget front;
  final Widget back;
  final VoidCallback? onTap;
  final Duration duration;

  const Flip3DCard({
    super.key,
    required this.isFlipped,
    required this.front,
    required this.back,
    this.onTap,
    this.duration = const Duration(milliseconds: 620),
  });

  @override
  State<Flip3DCard> createState() => _Flip3DCardState();
}

class _Flip3DCardState extends State<Flip3DCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _flipAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.isFlipped ? 1.0 : 0.0,
    );
    _flipAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant Flip3DCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFlipped != widget.isFlipped) {
      if (widget.isFlipped) {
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
    return Tilt3DCard(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _flipAnim,
        builder: (context, _) {
          final angle = _flipAnim.value * math.pi;
          final showBack = angle >= (math.pi / 2);
          final scale = 1.0 - (0.06 * math.sin(angle));

          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0014)
              ..rotateY(angle)
              ..scaleByDouble(scale, scale, 1.0, 1.0),
            child: showBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: widget.back,
                  )
                : widget.front,
          );
        },
      ),
    );
  }
}

class StorySmallCapsTag extends StatelessWidget {
  final String text;
  final Color? accent;

  const StorySmallCapsTag({
    super.key,
    required this.text,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final c = accent ?? AppTheme.accentCyan;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.withValues(alpha: 0.45), width: 1.0),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: c,
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.8,
        ),
      ),
    );
  }
}

class AnimatedEqualizerBars extends StatelessWidget {
  final Animation<double> animation;
  final bool active;
  final Color color;

  const AnimatedEqualizerBars({
    super.key,
    required this.animation,
    required this.active,
    this.color = AppTheme.accentCyan,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value * math.pi * 8;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(4, (i) {
            final factor = active
                ? 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t + i * 1.3))
                : 0.25 + (i % 2) * 0.20;
            return Container(
              width: 3.2,
              height: 16 * factor,
              margin: const EdgeInsets.symmetric(horizontal: 1.3),
              decoration: BoxDecoration(
                color: active ? color : Colors.white38,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}
