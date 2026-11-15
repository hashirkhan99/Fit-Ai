import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/body_scan_service.dart';
import '../services/meal_store.dart';
import '../widgets/glass_widgets.dart';

/// Full-body photo -> posture problems, exercises and things to avoid.
class BodyScannerScreen extends StatefulWidget {
  const BodyScannerScreen({super.key});

  @override
  State<BodyScannerScreen> createState() => _BodyScannerScreenState();
}

class _BodyScannerScreenState extends State<BodyScannerScreen>
    with SingleTickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  Uint8List? _bytes;
  Size? _imgSize;
  BodyReport? _report;
  bool _scanning = false;
  String? _error;
  int _tab = 0; // 0 Overview, 1 Posture, 2 Exercises
  int? _selected; // selected posture issue

  static const double _stageHeight = 440;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  // ======================= ACTIONS =======================

  Future<void> _pick(ImageSource source) async {
    try {
      final f = await _picker.pickImage(source: source, maxWidth: 768, imageQuality: 70);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      final img = await decodeImageFromList(bytes);
      final size = Size(img.width.toDouble(), img.height.toDouble());
      img.dispose();
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _imgSize = size;
        _report = null;
        _error = null;
        _selected = null;
        _tab = 0;
      });
      _analyze();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not open the photo. Please try again.');
    }
  }

  Future<void> _analyze() async {
    final bytes = _bytes;
    if (bytes == null) return;
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      final report = await BodyScanService.analyze(bytes);
      if (mounted) setState(() => _report = report);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _reset() {
    setState(() {
      _bytes = null;
      _imgSize = null;
      _report = null;
      _error = null;
      _selected = null;
      _scanning = false;
      _tab = 0;
    });
  }

  void _showTips() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
        decoration: const BoxDecoration(
          color: Color(0xFF1B1E1C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('For the best scan',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              for (final t in const [
                'Stand about 2 metres from the camera',
                'Show your whole body, head to feet',
                'Face the camera with arms relaxed at your sides',
                'Wear fitted clothes and use good light',
                'Ask a friend to take the photo, or prop up your phone',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 18, color: kGreen),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(t,
                              style: const TextStyle(color: Colors.white70, height: 1.3))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ======================= BUILD =======================

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: kBg,
      body: Stack(
        children: [
          const Positioned(
              left: -130, top: -60, child: GlowOrb(size: 400, color: Color(0xFF2E7D32))),
          const Positioned(right: -150, top: 420, child: GlowOrb(size: 400, color: kOrange)),
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, top + 10, 16, 130),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                const SizedBox(height: 12),
                _privacyNote(),
                const SizedBox(height: 14),
                _stage(),
                const SizedBox(height: 14),
                _actions(),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  _errorCard(),
                ],
                if (_report != null) ...[
                  const SizedBox(height: 18),
                  if (!_report!.valid) _invalidCard() else ..._results(),
                ],
                const SizedBox(height: 18),
                const Center(
                  child: Text(
                    'AI estimates only. Not medical advice. See a professional for pain or injury.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white30, fontSize: 11, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================= HEADER =======================

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: GlassCard(
            radius: 30,
            blur: 16,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: kGreen.withOpacity(0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.accessibility_new_rounded, size: 20, color: kGreen),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Body Scanner',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      Text('Posture and exercise check',
                          style: TextStyle(fontSize: 11.5, color: Colors.white60)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        GlassCard(
          onTap: _bytes == null ? _showTips : _reset,
          radius: 24,
          blur: 14,
          padding: const EdgeInsets.all(14),
          child: Icon(_bytes == null ? Icons.info_outline_rounded : Icons.refresh_rounded,
              size: 22),
        ),
      ],
    );
  }

  Widget _privacyNote() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: kGreen.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kGreen.withOpacity(0.25)),
      ),
      child: const Row(
        children: [
          Icon(Icons.lock_outline_rounded, size: 18, color: kGreen),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your photo is sent securely to Google Gemini for analysis. Fitai does not save it.',
              style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  // ======================= STAGE =======================

  Widget _stage() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(36),
      child: Container(
        height: _stageHeight,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1E2420), Color(0xFF141714)],
          ),
          border: Border.all(color: Colors.white.withOpacity(0.12), width: 1.2),
          borderRadius: BorderRadius.circular(36),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final box = Size(c.maxWidth, c.maxHeight);
            return Stack(
              fit: StackFit.expand,
              children: [
                // Holographic grid + platform ring (like the reference)
                CustomPaint(painter: _GridPainter()),
                if (_bytes == null)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _pick(ImageSource.camera),
                    child: _emptyStage(),
                  )
                else
                  ..._photoLayers(box),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _emptyStage() {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final pulse = 1 + 0.05 * math.sin(_anim.value * 2 * math.pi);
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _SilhouettePainter()),
            Align(
              alignment: const Alignment(0, 0.82),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: pulse,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.12),
                        border: Border.all(color: Colors.white.withOpacity(0.3)),
                      ),
                      child: const Icon(Icons.camera_alt_rounded, size: 26),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('Tap to scan your body',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  const SizedBox(height: 2),
                  const Text('Stand 2 m away, full body in frame',
                      style: TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _photoLayers(Size box) {
    final img = _imgSize ?? const Size(3, 4);
    final scale = math.min(box.width / img.width, box.height / img.height);
    final w = img.width * scale;
    final h = img.height * scale;
    final rect = Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
    final issues = _report != null && _report!.valid ? _report!.issues : const <PostureIssue>[];

    return [
      Positioned.fromRect(
        rect: rect,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Image.memory(_bytes!, fit: BoxFit.cover),
        ),
      ),
      // Scanning effect
      if (_scanning)
        Positioned.fromRect(
          rect: rect,
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, _) {
                  final y = (math.sin(_anim.value * 2 * math.pi) + 1) / 2;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(color: kGreen.withOpacity(0.10)),
                      Align(
                        alignment: Alignment(0, -1 + 2 * y),
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Colors.transparent, kGreen, Colors.transparent]),
                            boxShadow: [
                              BoxShadow(
                                  color: kGreen.withOpacity(0.8), blurRadius: 16, spreadRadius: 2),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      if (_scanning)
        Align(
          alignment: const Alignment(0, 0.94),
          child: GlassCard(
            radius: 20,
            blur: 12,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kGreen),
                ),
                SizedBox(width: 10),
                Text('Analyzing posture...',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      // Issue markers
      for (var i = 0; i < issues.length; i++) _marker(i, issues[i], rect, box),
    ];
  }

  Widget _marker(int i, PostureIssue issue, Rect rect, Size box) {
    final cx = rect.left + issue.x * rect.width;
    final cy = rect.top + issue.y * rect.height;
    final color = _severityColor(issue.severity);
    final selected = _selected == i;

    return Positioned(
      left: cx - 20,
      top: cy - 20,
      width: 40,
      height: 40,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _selected = i;
          _tab = 1;
        }),
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = (_anim.value + i * 0.2) % 1.0;
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 14 + 26 * t,
                  height: 14 + 26 * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withOpacity((1 - t) * 0.35),
                  ),
                ),
                Container(
                  width: selected ? 26 : 22,
                  height: selected ? 26 : 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: Border.all(color: Colors.white, width: selected ? 2.5 : 1.8),
                    boxShadow: [BoxShadow(color: color.withOpacity(0.7), blurRadius: 10)],
                  ),
                  child: Text('${i + 1}',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ======================= ACTIONS =======================

  Widget _actions() {
    final hasPhoto = _bytes != null;
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                foregroundColor: Colors.black,
                disabledBackgroundColor: kGreen.withOpacity(0.35),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
              ),
              onPressed: _scanning ? null : () => _pick(ImageSource.camera),
              icon: Icon(hasPhoto ? Icons.refresh_rounded : Icons.camera_alt_rounded, size: 20),
              label: Text(hasPhoto ? 'Retake photo' : 'Scan body',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        GlassCard(
          onTap: _scanning ? null : () => _pick(ImageSource.gallery),
          radius: 27,
          blur: 12,
          padding: const EdgeInsets.all(15),
          child: const Icon(Icons.photo_library_outlined, size: 22),
        ),
      ],
    );
  }

  Widget _errorCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.redAccent.withOpacity(0.16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error ?? '', style: const TextStyle(fontSize: 13.5, height: 1.35)),
          if (_bytes != null && !_scanning) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _analyze,
              child: const Text('Try again',
                  style: TextStyle(color: kGreen, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _invalidCard() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: kOrange),
              SizedBox(width: 10),
              Text('We could not see your full body',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _report!.photoIssue.isNotEmpty
                ? _report!.photoIssue
                : 'Stand about 2 metres back so your whole body, head to feet, is in the photo.',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
        ],
      ),
    );
  }

  // ======================= RESULTS =======================

  List<Widget> _results() {
    final r = _report!;
    return [
      _segmented(r),
      const SizedBox(height: 14),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
          key: ValueKey(_tab),
          child: _tab == 0
              ? _overview(r)
              : (_tab == 1 ? _postureList(r) : _exerciseList(r)),
        ),
      ),
    ];
  }

  Widget _segmented(BodyReport r) {
    final labels = ['Overview', 'Posture (${r.issues.length})', 'Exercises (${r.exercises.length})'];
    return GlassCard(
      radius: 28,
      blur: 16,
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _tab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: _tab == i ? kGreen.withOpacity(0.25) : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: _tab == i ? kGreen : Colors.white60,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Color _scoreColor(int s) => s >= 80 ? kGreen : (s >= 60 ? Colors.orangeAccent : Colors.redAccent);

  Color _severityColor(String s) {
    switch (s) {
      case 'notable':
        return Colors.redAccent;
      case 'moderate':
        return Colors.deepOrangeAccent;
      default:
        return kOrange;
    }
  }

  // ---- Overview ----
  Widget _overview(BodyReport r) {
    final sc = _scoreColor(r.score);
    final label = r.score >= 80 ? 'Good posture' : (r.score >= 60 ? 'Room to improve' : 'Needs attention');
    return Column(
      children: [
        if (r.buildType.isNotEmpty || r.overall > 0) ...[
          _bodyOverview(r),
          const SizedBox(height: 12),
        ],
        GlassCard(
          child: Row(
            children: [
              CalorieRing(
                size: 112,
                stroke: 11,
                value: r.score.toDouble(),
                max: 100,
                color: sc,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${r.score}',
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                    const Text('posture',
                        style: TextStyle(fontSize: 10.5, color: Colors.white54)),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: sc)),
                    const SizedBox(height: 6),
                    Text(r.summary,
                        style: const TextStyle(
                            fontSize: 13, color: Colors.white70, height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (r.strengths.isNotEmpty) ...[
          const SizedBox(height: 12),
          _listCard('Good points', Icons.check_circle_rounded, kGreen, r.strengths),
        ],
        if (r.priorities.isNotEmpty) ...[
          const SizedBox(height: 12),
          _listCard('Health priorities', Icons.flag_rounded, kOrange, r.priorities),
        ],
        if (r.avoid.isNotEmpty) ...[
          const SizedBox(height: 12),
          _listCard('Avoid', Icons.block_rounded, Colors.redAccent, r.avoid),
        ],
        if (r.seeProfessional.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          GlassCard(
            tint: kOrange,
            opacity: 0.08,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.medical_services_outlined, color: kOrange, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(r.seeProfessional,
                      style: const TextStyle(
                          fontSize: 13, color: Colors.white70, height: 1.4)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ---- Body overview: build, body fat, overall rating, healthy weight range ----
  Color _buildColor(String b) {
    switch (b) {
      case 'underweight':
        return const Color(0xFF64B5F6);
      case 'overweight':
        return Colors.orangeAccent;
      case 'obese':
        return Colors.redAccent;
      default:
        return kGreen;
    }
  }

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Widget _bodyOverview(BodyReport r) {
    final p = MealStore.instance.profile;
    final sc = _scoreColor(r.overall);
    final label = r.overall >= 80
        ? 'Excellent'
        : (r.overall >= 65 ? 'Good' : (r.overall >= 50 ? 'Fair' : 'Needs work'));

    String? weightLine;
    if (p.age >= 18) {
      final range = '${p.healthyMinKg.round()}-${p.healthyMaxKg.round()} kg';
      final over = p.weightKg - p.healthyMaxKg;
      final under = p.healthyMinKg - p.weightKg;
      if (over > 1) {
        weightLine =
            'Healthy weight for your height: $range. You are about ${over.round()} kg above it.';
      } else if (under > 1) {
        weightLine =
            'Healthy weight for your height: $range. You are about ${under.round()} kg below it.';
      } else {
        weightLine = 'Your weight is inside the healthy range for your height ($range).';
      }
    }

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CalorieRing(
                size: 104,
                stroke: 11,
                value: r.overall.toDouble(),
                max: 100,
                color: sc,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${r.overall}',
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                    const Text('overall',
                        style: TextStyle(fontSize: 10.5, color: Colors.white54)),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Body overview',
                        style: TextStyle(fontSize: 12, color: Colors.white54)),
                    const SizedBox(height: 2),
                    Text(label,
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w900, color: sc)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (r.buildType.isNotEmpty)
                          _chip('Build: ${_cap(r.buildType)}', _buildColor(r.buildType)),
                        if (r.bodyFat.isNotEmpty)
                          _chip('Body fat: ${_cap(r.bodyFat)}', _buildColor(r.buildType)),
                        _chip('BMI ${p.bmi.toStringAsFixed(1)}  ${p.bmiLabel}', p.bmiColor),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (r.buildNote.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(r.buildNote,
                style: const TextStyle(fontSize: 13, color: Colors.white70, height: 1.4)),
          ],
          if (weightLine != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.monitor_weight_outlined, size: 16, color: Colors.white54),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(weightLine,
                        style: const TextStyle(
                            fontSize: 12.5, color: Colors.white70, height: 1.4)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'Body build and body fat are rough visual estimates. Your BMI comes from the height and weight in your profile.',
            style: TextStyle(fontSize: 11, color: Colors.white30, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _listCard(String title, IconData icon, Color color, List<String> items) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(items[i],
                      style: const TextStyle(
                          fontSize: 13.5, color: Colors.white70, height: 1.35)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---- Posture ----
  Widget _postureList(BodyReport r) {
    if (r.issues.isEmpty) {
      return GlassCard(
        child: const Row(
          children: [
            Icon(Icons.verified_rounded, color: kGreen),
            SizedBox(width: 12),
            Expanded(
              child: Text('No clear posture problems found in this photo. Nice work!',
                  style: TextStyle(color: Colors.white70, height: 1.4)),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < r.issues.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _issueCard(i, r.issues[i]),
        ],
      ],
    );
  }

  Widget _issueCard(int i, PostureIssue p) {
    final color = _severityColor(p.severity);
    final selected = _selected == i;
    return GestureDetector(
      onTap: () => setState(() => _selected = selected ? null : i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
              color: selected ? color.withOpacity(0.8) : Colors.transparent, width: 1.5),
        ),
        child: GlassCard(
          radius: 28,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                    child: Text('${i + 1}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.title,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        if (p.area.isNotEmpty)
                          Text(p.area,
                              style: const TextStyle(fontSize: 11.5, color: Colors.white54)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(p.severity,
                        style: TextStyle(
                            color: color, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              if (p.detail.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(p.detail,
                    style: const TextStyle(fontSize: 13, color: Colors.white70, height: 1.4)),
              ],
              if (p.fix.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: kGreen.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.tips_and_updates_rounded, size: 16, color: kGreen),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(p.fix,
                            style: const TextStyle(
                                fontSize: 12.5, color: Colors.white, height: 1.4)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---- Exercises ----
  Widget _exerciseList(BodyReport r) {
    if (r.exercises.isEmpty) {
      return GlassCard(
        child: const Text('No exercises suggested for this photo.',
            style: TextStyle(color: Colors.white70)),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < r.exercises.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _exerciseCard(r.exercises[i]),
        ],
      ],
    );
  }

  Widget _exerciseCard(ExerciseTip e) {
    return GlassCard(
      radius: 28,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration:
                BoxDecoration(color: kGreen.withOpacity(0.16), shape: BoxShape.circle),
            child: const Icon(Icons.fitness_center_rounded, size: 20, color: kGreen),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (e.target.isNotEmpty) _chip(e.target, kOrange),
                    if (e.sets.isNotEmpty) _chip(e.sets, kGreen),
                  ],
                ),
                if (e.why.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(e.why,
                      style: const TextStyle(
                          fontSize: 12.5, color: Colors.white60, height: 1.4)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withOpacity(0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withOpacity(0.35)),
      ),
      child: Text(text,
          style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w800)),
    );
  }
}

// ======================= PAINTERS =======================

/// Curved holographic grid and a platform ring, like the reference screen.
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withOpacity(0.05);

    final cx = size.width / 2;
    // Vertical lines fanning out from the centre
    for (var i = -7; i <= 7; i++) {
      final bx = cx + i * size.width * 0.085;
      final tx = cx + i * size.width * 0.05;
      canvas.drawLine(Offset(bx, size.height), Offset(tx, 0), line);
    }
    // Horizontal curved lines
    for (var j = 1; j <= 11; j++) {
      final y = size.height * math.pow(j / 12, 1.15).toDouble();
      final p = Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(cx, y - 16, size.width, y);
      canvas.drawPath(p, line);
    }
    // Platform ring
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = kGreen.withOpacity(0.35);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, size.height - 22), width: size.width * 0.78, height: 30),
      ring,
    );
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}

/// Simple body outline shown before a photo is taken.
class _SilhouettePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final top = size.height * 0.07;
    final h = size.height * 0.66;

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withOpacity(0.30);
    final fill = Paint()..color = Colors.white.withOpacity(0.04);

    final headR = h * 0.055;
    final headC = Offset(cx, top + headR);
    final shoulderY = top + h * 0.17;
    final shoulderW = h * 0.15;
    final hipY = top + h * 0.52;
    final hipW = h * 0.10;
    final footY = top + h;

    final body = Path()
      ..moveTo(cx - h * 0.03, top + headR * 2)
      ..lineTo(cx - h * 0.03, shoulderY - h * 0.02)
      ..lineTo(cx - shoulderW, shoulderY)
      ..lineTo(cx - shoulderW - h * 0.04, top + h * 0.47)
      ..lineTo(cx - shoulderW - h * 0.035, top + h * 0.56)
      ..moveTo(cx - shoulderW, shoulderY)
      ..lineTo(cx - hipW, hipY)
      ..lineTo(cx - h * 0.075, footY)
      ..lineTo(cx - h * 0.02, footY)
      ..lineTo(cx, top + h * 0.58)
      ..lineTo(cx + h * 0.02, footY)
      ..lineTo(cx + h * 0.075, footY)
      ..lineTo(cx + hipW, hipY)
      ..lineTo(cx + shoulderW, shoulderY)
      ..lineTo(cx + shoulderW + h * 0.04, top + h * 0.47)
      ..lineTo(cx + shoulderW + h * 0.035, top + h * 0.56)
      ..moveTo(cx + shoulderW, shoulderY)
      ..lineTo(cx + h * 0.03, shoulderY - h * 0.02)
      ..lineTo(cx + h * 0.03, top + headR * 2);

    canvas.drawCircle(headC, headR, fill);
    canvas.drawCircle(headC, headR, stroke);
    canvas.drawPath(body, stroke);
  }

  @override
  bool shouldRepaint(_SilhouettePainter old) => false;
}
