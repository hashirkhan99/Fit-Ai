import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/gemini_service.dart';
import '../services/meal_store.dart';
import '../widgets/glass_widgets.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with SingleTickerProviderStateMixin {
  // ---- Rug image geometry (pixels in the original 768 x 1376 image) ----
  // If you ever swap the background, only change these numbers.
  static const _bgAsset = 'assets/images/scanner_bg.jpg';
  static const _imgW = 768.0;
  static const _imgH = 1376.0;
  static const _plateCx = 385.0; // plate centre x
  static const _plateCy = 400.0; // plate centre y
  static const _plateR = 172.0; // inner plate radius
  static const _trayScale = 1.36; // outer brass tray radius / plate radius

  final GeminiService _gemini = GeminiService();
  final ImagePicker _picker = ImagePicker();
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  Uint8List? _bytes;
  Meal? _meal;
  bool _loading = false;
  bool _saved = false;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _captureOrPick(ImageSource source) async {
    final XFile? file = await _picker.pickImage(
        source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
    if (file == null) return;

    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _loading = true;
      _meal = null;
      _saved = false;
    });

    try {
      final result = await _gemini.analyzeMeal(bytes);
      if (!mounted) return;
      setState(() => _meal = Meal.fromAnalysis(Map<String, dynamic>.from(result), bytes));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            content: Text(e is NotFoodException
                ? e.message
                : 'Could not analyze this photo: ${e.toString().replaceFirst('Exception: ', '')}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Clears the photo and result, back to the start: camera or gallery.
  void _reset() {
    setState(() {
      _bytes = null;
      _meal = null;
      _saved = false;
      _loading = false;
    });
  }

  void _save() {
    if (_meal == null || _saved) return;
    MealStore.instance.add(_meal!).catchError((e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          content: Text('Could not save this meal: $e'),
        ),
      );
    });
    setState(() => _saved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF384E33),
        behavior: SnackBarBehavior.floating,
        content: const Text('Added to your diary'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final h = box.maxHeight;
          // Same maths BoxFit.cover + topCenter uses, so the plate overlay lines up.
          final scale = math.max(w / _imgW, h / _imgH);
          final cx = (w - _imgW * scale) / 2 + _plateCx * scale;
          final cy = _plateCy * scale;
          final r = _plateR * scale;
          final panelTop = cy + r * _trayScale + 18;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Image.asset(_bgAsset, fit: BoxFit.cover, alignment: Alignment.topCenter),
              ),
              // Shading so glass and text stay readable on the rug.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.45),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withOpacity(0.55),
                      ],
                      stops: const [0, 0.2, 0.5, 1],
                    ),
                  ),
                ),
              ),

              // The camera photo goes inside the plate.
              Positioned(
                left: cx - r,
                top: cy - r,
                width: r * 2,
                height: r * 2,
                child: _PlateScanner(
                  bytes: _bytes,
                  loading: _loading,
                  anim: _anim,
                  onTap: _loading ? null : () => _captureOrPick(ImageSource.camera),
                ),
              ),

              // Title pill
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Center(
                      child: GlassCard(
                        radius: 24,
                        blur: 14,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.center_focus_strong_rounded, color: kGreen, size: 18),
                            SizedBox(width: 8),
                            Text('Scan your plate',
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Lower glass panel
              Positioned(
                left: 16,
                right: 16,
                top: panelTop,
                bottom: 0,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 120),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: _loading
                        ? _loadingCard()
                        : (_meal != null ? _resultCard(_meal!) : _idleCard()),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ---------------- Cards ----------------

  Widget _idleCard() {
    return GlassCard(
      key: const ValueKey('idle'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Snap your dish',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text(
            'Your photo appears inside the plate above. Use good light and keep the whole dish in frame for a better estimate.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _primaryButton(Icons.camera_alt_rounded, 'Scan meal',
                  () => _captureOrPick(ImageSource.camera))),
              const SizedBox(width: 12),
              _glassIconButton(Icons.photo_library_outlined,
                  () => _captureOrPick(ImageSource.gallery)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _loadingCard() {
    return GlassCard(
      key: const ValueKey('loading'),
      child: const Row(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 3, color: kGreen),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Analyzing your meal',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                SizedBox(height: 2),
                Text('Estimating ingredients, calories and macros',
                    style: TextStyle(fontSize: 12, color: Colors.white60)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(Meal m) {
    final target = MealStore.instance.profile.targetKcal;
    final pK = m.protein * 4, cK = m.carbs * 4, fK = m.fat * 9;
    final total = pK + cK + fK;
    double share(double k) => total <= 0 ? 0 : k / total;
    final pct = target <= 0 ? 0 : (m.calories / target * 100).round();
    final vc = verdictColor(m.verdict);

    return GlassCard(
      key: const ValueKey('result'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  m.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.1),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: vc.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: vc.withOpacity(0.5)),
                ),
                child: Text(m.verdict,
                    style: TextStyle(color: vc, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Column(
                children: [
                  CalorieRing(
                    size: 112,
                    stroke: 11,
                    value: m.calories.toDouble(),
                    max: target.toDouble(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${m.calories}',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                        const Text('kcal', style: TextStyle(fontSize: 11, color: Colors.white54)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('$pct% of daily goal',
                      style: const TextStyle(fontSize: 11, color: Colors.white54)),
                ],
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: [
                    _macroBar('Protein', m.protein, share(pK), const Color(0xFF64B5F6)),
                    const SizedBox(height: 12),
                    _macroBar('Carbs', m.carbs, share(cK), kOrange),
                    const SizedBox(height: 12),
                    _macroBar('Fat', m.fat, share(fK), const Color(0xFFE57AB8)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: kOrange, size: 18),
              const SizedBox(width: 6),
              Text('FitAI score  ${m.score}/10',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(10, (i) {
              final on = i < m.score;
              return Expanded(
                child: Container(
                  height: 6,
                  margin: EdgeInsets.only(right: i == 9 ? 0 : 4),
                  decoration: BoxDecoration(
                    color: on ? vc : Colors.white12,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              );
            }),
          ),
          if (m.feedback.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(m.feedback,
                style: const TextStyle(fontSize: 13.5, color: Colors.white70, height: 1.45)),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              _deleteButton(_reset),
              const SizedBox(width: 12),
              Expanded(
                child: _primaryButton(
                  _saved ? Icons.check_rounded : Icons.add_rounded,
                  _saved ? 'Added to diary' : 'Add to diary',
                  _saved ? null : _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _macroBar(String label, double grams, double fraction, Color color) {
    return Column(
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
            const Spacer(),
            Text('${grams.round()} g',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: fraction),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => LinearProgressIndicator(
              value: v,
              minHeight: 6,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ],
    );
  }

  Widget _primaryButton(IconData icon, String label, VoidCallback? onTap) {
    return SizedBox(
      height: 52,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: kGreen,
          foregroundColor: Colors.black,
          disabledBackgroundColor: kGreen.withOpacity(0.35),
          disabledForegroundColor: Colors.black54,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
      ),
    );
  }

  Widget _deleteButton(VoidCallback onTap) {
    return GlassCard(
      onTap: onTap,
      radius: 26,
      blur: 12,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 21),
          SizedBox(width: 6),
          Text('Delete',
              style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _glassIconButton(IconData icon, VoidCallback onTap) {
    return GlassCard(
      onTap: onTap,
      radius: 26,
      blur: 12,
      padding: const EdgeInsets.all(15),
      child: Icon(icon, color: Colors.white, size: 22),
    );
  }
}

// =====================================================
// The circular window in the rug's plate
// =====================================================
class _PlateScanner extends StatelessWidget {
  const _PlateScanner({
    required this.bytes,
    required this.loading,
    required this.anim,
    required this.onTap,
  });

  final Uint8List? bytes;
  final bool loading;
  final Animation<double> anim;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, _) {
          final t = anim.value;
          final pulse = 1 + 0.06 * math.sin(t * 2 * math.pi);
          final scanY = (math.sin(t * 2 * math.pi) + 1) / 2;

          return Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              // Glow behind the plate
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: kGreen.withOpacity(loading ? 0.45 : 0.18),
                      blurRadius: 34,
                      spreadRadius: 4,
                    ),
                  ],
                ),
              ),
              // Brass rim + content
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD9B46A), width: 5),
                ),
                child: ClipOval(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (bytes != null)
                        Image.memory(bytes!, fit: BoxFit.cover)
                      else
                        // Idle: dim the sample dish and invite a tap.
                        BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                          child: Container(
                            color: Colors.black.withOpacity(0.38),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Transform.scale(
                                    scale: pulse,
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white.withOpacity(0.16),
                                        border: Border.all(color: Colors.white.withOpacity(0.35)),
                                      ),
                                      child: const Icon(Icons.camera_alt_rounded,
                                          color: Colors.white, size: 30),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  const Text('Tap to scan',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (loading) ...[
                        Container(color: kGreen.withOpacity(0.12)),
                        Align(
                          alignment: Alignment(0, -1 + 2 * scanY),
                          child: Container(
                            height: 3,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Colors.transparent, kGreen, Colors.transparent],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: kGreen.withOpacity(0.8),
                                  blurRadius: 16,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              // Camera button: always visible once a photo is on the plate, so you can scan again.
              if (bytes != null && !loading)
                Align(
                  alignment: const Alignment(0.72, 0.72),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: kGreen,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.4),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: Colors.black, size: 24),
                  ),
                ),
              // Dashed scanning ring
              Positioned(
                left: -14,
                top: -14,
                right: -14,
                bottom: -14,
                child: IgnorePointer(
                  child: CustomPaint(painter: _ScanRingPainter(t, loading)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScanRingPainter extends CustomPainter {
  _ScanRingPainter(this.t, this.loading);
  final double t;
  final bool loading;

  @override
  void paint(Canvas canvas, Size size) {
    const dashes = 48;
    const step = 2 * math.pi / dashes;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: size.width / 2 - 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = kGreen.withOpacity(loading ? 0.95 : 0.55);

    // Idle: one dash of drift per loop (seamless). Loading: a full spin.
    final rotation = loading ? t * 2 * math.pi : t * step;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, rotation + i * step, step * 0.5, false, paint);
    }
  }

  @override
  bool shouldRepaint(_ScanRingPainter old) => old.t != t || old.loading != loading;
}
