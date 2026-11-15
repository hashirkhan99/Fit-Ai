import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/meal_store.dart';

const kGreen = Color(0xFF90D06B);
const kBg = Color(0xFF0F110E);
const kOrange = Color(0xFFFFB057);

Color verdictColor(String v) =>
    v == 'Consume' ? kGreen : (v == 'Avoid' ? Colors.redAccent : Colors.orangeAccent);

/// Frosted-glass container (blur + translucent gradient + light border).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 28,
    this.blur = 20,
    this.tint = Colors.white,
    this.opacity = 0.10,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final double blur;
  final Color tint;
  final double opacity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    Widget card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: br,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tint.withOpacity(opacity + 0.08),
                  tint.withOpacity(opacity * 0.4),
                ],
              ),
              border: Border.all(color: Colors.white.withOpacity(0.18), width: 1.2),
            ),
            child: child,
          ),
        ),
      ),
    );
    if (onTap != null) card = GestureDetector(onTap: onTap, child: card);
    return card;
  }
}

/// Soft coloured glow placed behind glass so the blur is visible.
class GlowOrb extends StatelessWidget {
  const GlowOrb({super.key, required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withOpacity(0.32), color.withOpacity(0)],
          ),
        ),
      ),
    );
  }
}

/// Animated circular progress ring with an optional centre widget.
class CalorieRing extends StatelessWidget {
  const CalorieRing({
    super.key,
    required this.value,
    required this.max,
    this.size = 120,
    this.stroke = 12,
    this.color = kGreen,
    this.child,
  });

  final double value;
  final double max;
  final double size;
  final double stroke;
  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final target = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0).toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(t, color, stroke),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.color, this.stroke);
  final double progress;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2 + 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.white.withOpacity(0.10);
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (progress <= 0) return;

    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color.withOpacity(0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, glow);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.stroke != stroke;
}

/// Shows a meal photo from memory or network, with a safe fallback.
class MealImage extends StatelessWidget {
  const MealImage(this.meal, {super.key, this.fit = BoxFit.cover});
  final Meal meal;
  final BoxFit fit;

  Widget _fallback() => Container(
        color: const Color(0xFF1B1E1C),
        child: const Center(
          child: Icon(Icons.restaurant_rounded, color: Colors.white24, size: 28),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (meal.imageBytes != null) {
      return Image.memory(meal.imageBytes!, fit: fit, width: double.infinity, height: double.infinity);
    }
    if (meal.imageUrl != null) {
      return Image.network(
        meal.imageUrl!,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    return _fallback();
  }
}
