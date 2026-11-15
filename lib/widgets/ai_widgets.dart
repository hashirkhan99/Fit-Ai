import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'glass_widgets.dart';

// ======================================================
// Four-point sparkle (same idea as the Gemini logo)
// ======================================================
class GeminiStar extends StatelessWidget {
  const GeminiStar({
    super.key,
    this.size = 24,
    this.colors = const [kGreen, Color(0xFFE6F7B5), kOrange],
    this.glow = true,
  });

  final double size;
  final List<Color> colors;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StarPainter(colors, glow),
    );
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.colors, this.glow);
  final List<Color> colors;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final k = r * 0.12; // how much the sides pinch towards the centre

    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + k, c.dy - k, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + k, c.dy + k, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - k, c.dy + k, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - k, c.dy - k, c.dx, c.dy - r)
      ..close();

    if (glow) {
      canvas.drawPath(
        path,
        Paint()
          ..color = colors.first.withOpacity(0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.35),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.colors != colors || old.glow != glow;
}

/// The star inside a frosted glass circle (used for the AI tab and chat header).
class GlassStarBadge extends StatelessWidget {
  const GlassStarBadge({super.key, this.size = 44, this.onTap, this.selected = false});
  final double size;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      radius: size,
      blur: 14,
      tint: selected ? kGreen : Colors.white,
      opacity: selected ? 0.22 : 0.10,
      padding: EdgeInsets.all(size * 0.27),
      child: GeminiStar(size: size * 0.46),
    );
  }
}

// ======================================================
// Animated glowing ball
// ======================================================
class AiOrb extends StatefulWidget {
  const AiOrb({super.key, required this.size, this.active = false});

  final double size;

  /// When true the orb swirls faster and sends out ripples (AI is thinking).
  final bool active;

  @override
  State<AiOrb> createState() => _AiOrbState();
}

class _AiOrbState extends State<AiOrb> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _phase = ValueNotifier<double>(0);
  Duration _last = Duration.zero;
  double _speed = 1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final dt = (elapsed - _last).inMicroseconds / 1e6;
      _last = elapsed;
      // Ease towards the target speed so there is no sudden jump.
      final target = widget.active ? 2.8 : 1.0;
      _speed += (target - _speed) * math.min(1.0, dt * 4);
      _phase.value += dt * _speed;
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _OrbPainter(_phase, widget.active),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.phase, this.active) : super(repaint: phase);
  final ValueNotifier<double> phase;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final t = phase.value;
    final c = size.center(Offset.zero);
    final base = size.shortestSide / 2 * 0.58;
    final pulse = 1 + (active ? 0.06 : 0.035) * math.sin(t * 1.7);
    final r = base * pulse;
    final rect = Rect.fromCircle(center: c, radius: r);

    // Halo
    final haloR = r * (active ? 2.1 : 1.8);
    canvas.drawCircle(
      c,
      haloR,
      Paint()
        ..shader = RadialGradient(
          colors: [kGreen.withOpacity(active ? 0.42 : 0.30), kGreen.withOpacity(0)],
        ).createShader(Rect.fromCircle(center: c, radius: haloR)),
    );

    // Ripples while thinking
    if (active) {
      for (var i = 0; i < 3; i++) {
        final p = (t * 0.45 + i / 3) % 1.0;
        canvas.drawCircle(
          c,
          r * (1 + p * 0.9),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = kGreen.withOpacity((1 - p) * 0.4),
        );
      }
    }

    // Sphere body
    canvas.save();
    canvas.clipPath(Path()..addOval(rect));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(-0.35 + 0.15 * math.sin(t * 0.7), -0.4 + 0.15 * math.cos(t * 0.9)),
          radius: 1.0,
          colors: const [
            Color(0xFFEFFBD2),
            kGreen,
            Color(0xFF3F8F34),
            Color(0xFF123018),
          ],
          stops: const [0, 0.3, 0.7, 1],
        ).createShader(rect),
    );

    // Drifting colour blobs inside the sphere
    void blob(Color color, double speed, double offset, double radius, double alpha) {
      final o = c +
          Offset(math.cos(t * speed + offset) * r * 0.45,
              math.sin(t * speed * 1.3 + offset) * r * 0.45);
      canvas.drawCircle(
        o,
        r * radius,
        Paint()
          ..color = color.withOpacity(alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.28),
      );
    }

    blob(Colors.white, 0.55, 0.0, 0.34, 0.50);
    blob(kOrange, 0.80, 2.1, 0.30, 0.45);
    blob(const Color(0xFF0B2A12), 0.62, 4.0, 0.40, 0.55);
    blob(const Color(0xFFB8F27A), 0.95, 5.3, 0.25, 0.45);
    canvas.restore();

    // Rim light and highlight
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withOpacity(0.28),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(-r * 0.35, -r * 0.5),
        width: r * 0.55,
        height: r * 0.28,
      ),
      Paint()
        ..color = Colors.white.withOpacity(0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08),
    );
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.active != active;
}
