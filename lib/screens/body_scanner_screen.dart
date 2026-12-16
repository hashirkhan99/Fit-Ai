import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/body_scan_service.dart';
import '../services/fitness_store.dart';
import '../services/meal_store.dart';
import '../widgets/glass_widgets.dart';
import '../services/video_links.dart';
import 'plan_screen.dart';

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
  bool _savingScan = false;
  bool _scanSaved = false; // this report is already on the profile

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
      if (mounted) {
        setState(() {
          _report = report;
          _scanSaved = false;
        });
      }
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
          // Animated scan chamber behind everything (like the food scanner's rug).
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, _) => CustomPaint(painter: _ChamberPainter(_anim.value)),
              ),
            ),
          ),
          ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, top + 8, 16, 130),
            children: [
              _titleBar(),
              const SizedBox(height: 18),
              _scanPod(),
              const SizedBox(height: 18),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: _scanning
                    ? _loadingCard()
                    : (_bytes == null
                        ? _idleCard()
                        : KeyedSubtree(key: const ValueKey('act'), child: _actions())),
              ),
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
        ],
      ),
    );
  }

  // ======================= TITLE =======================

  Widget _titleBar() {
    return SizedBox(
      height: 48,
      child: Stack(
        children: [
          Center(
            child: GlassCard(
              radius: 24,
              blur: 14,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.accessibility_new_rounded, color: kGreen, size: 18),
                  SizedBox(width: 8),
                  Text('Scan your body', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: GlassCard(
              onTap: _bytes == null ? _showTips : (_scanning ? null : _reset),
              radius: 24,
              blur: 14,
              padding: const EdgeInsets.all(12),
              child: Icon(_bytes == null ? Icons.info_outline_rounded : Icons.delete_outline_rounded, size: 21),
            ),
          ),
        ],
      ),
    );
  }

  // ======================= PANEL CARDS =======================

  Widget _idleCard() {
    return GlassCard(
      key: const ValueKey('idle'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Strike your pose', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text(
            'One full-body photo and the AI checks your posture, body build and balance, '
            'then builds a workout for you with coach videos.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip('Posture score', kGreen),
              _chip('Body build', kOrange),
              _chip('Problem areas', Colors.redAccent),
              _chip('Workout + videos', const Color(0xFF64B5F6)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kGreen,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                    ),
                    onPressed: () => _pick(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded, size: 20),
                    label: const Text('Scan body',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              GlassCard(
                onTap: () => _pick(ImageSource.gallery),
                radius: 26,
                blur: 12,
                padding: const EdgeInsets.all(15),
                child: const Icon(Icons.photo_library_outlined, size: 22),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 14, color: Colors.white38),
              SizedBox(width: 6),
              Expanded(
                child: Text('Sent securely to Google Gemini. Only saved if you tap Save.',
                    style: TextStyle(color: Colors.white38, fontSize: 11.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _loadingCard() {
    const steps = ['Finding your body outline', 'Checking posture and balance', 'Picking your exercises'];
    return GlassCard(
      key: const ValueKey('loading'),
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          final step = (DateTime.now().second ~/ 4) % steps.length;
          return Row(
            children: [
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 3, color: kGreen),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Analyzing your body',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text('${steps[step]}...', style: const TextStyle(fontSize: 12, color: Colors.white60)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ======================= STAGE =======================

  Widget _scanPod() {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final podW = math.min(w * 0.70, 300.0);
      final podH = podW * 1.45;
      final left = (w - podW) / 2;
      final r = _report != null && _report!.valid ? _report : null;
      final side = math.max(0.0, left - 24);

      Widget hud(String a, String b, Color col) => GlassCard(
            radius: 16,
            blur: 12,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(a,
                    style: const TextStyle(fontSize: 9.5, color: Colors.white54, fontWeight: FontWeight.w700)),
                Text(b, style: TextStyle(fontSize: 13, color: col, fontWeight: FontWeight.w900)),
              ],
            ),
          );

      return SizedBox(
        height: podH + 46,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Glowing platform the pod stands on
            Positioned(
              left: left - podW * 0.22,
              width: podW * 1.44,
              top: podH - 22,
              height: 70,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) => CustomPaint(painter: _PlatformPainter(_anim.value, _scanning)),
                ),
              ),
            ),
            // The pod
            Positioned(
              left: left,
              top: 0,
              width: podW,
              height: podH,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(34),
                  boxShadow: [
                    BoxShadow(
                        color: kGreen.withOpacity(_scanning ? 0.45 : 0.18), blurRadius: 40, spreadRadius: 2),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(34),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF16201A), Color(0xFF0C110D)],
                      ),
                    ),
                    child: LayoutBuilder(builder: (context, bc) {
                      final box = Size(bc.maxWidth, bc.maxHeight);
                      return Stack(
                        fit: StackFit.expand,
                        children: [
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
                    }),
                  ),
                ),
              ),
            ),
            // Neon rim + corner brackets
            Positioned(
              left: left - 6,
              top: -6,
              width: podW + 12,
              height: podH + 12,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) => CustomPaint(painter: _PodFramePainter(_anim.value, _scanning)),
                ),
              ),
            ),
            // Floating HUD chips
            if (r != null) ...[
              Positioned(left: side, top: podH * 0.10, child: hud('POSTURE', '${r.score}/100', _scoreColor(r.score))),
              if (r.buildType.isNotEmpty)
                Positioned(
                    right: side, top: podH * 0.42, child: hud('BUILD', _cap(r.buildType), _buildColor(r.buildType))),
              Positioned(
                  left: side,
                  top: podH * 0.70,
                  child: hud('ISSUES', '${r.issues.length} found', r.issues.isEmpty ? kGreen : kOrange)),
            ] else if (_bytes == null) ...[
              Positioned(left: side, top: podH * 0.12, child: hud('STEP 1', 'Head to feet', kGreen)),
              Positioned(right: side, top: podH * 0.46, child: hud('STEP 2', '2 m away', kGreen)),
              Positioned(left: side, top: podH * 0.74, child: hud('STEP 3', 'Arms relaxed', kGreen)),
            ],
          ],
        ),
      );
    });
  }

  Widget _emptyStage() {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = _anim.value;
        final pulse = 1 + 0.05 * math.sin(t * 2 * math.pi);
        final y = (math.sin(t * 2 * math.pi) + 1) / 2;
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _SilhouettePainter()),
            // Slow scan sweep over the outline
            Align(
              alignment: Alignment(0, -0.9 + 1.5 * y),
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Colors.transparent, kGreen, Colors.transparent]),
                  boxShadow: [BoxShadow(color: kGreen.withOpacity(0.6), blurRadius: 12)],
                ),
              ),
            ),
            Align(
              alignment: const Alignment(0, 0.86),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: pulse,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: kGreen,
                        boxShadow: [BoxShadow(color: kGreen.withOpacity(0.5), blurRadius: 18)],
                      ),
                      child: const Icon(Icons.camera_alt_rounded, size: 24, color: Colors.black),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('Tap to scan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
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
                backgroundColor: hasPhoto ? const Color(0xFFFF6B6B) : kGreen,
                foregroundColor: Colors.black,
                disabledBackgroundColor: kGreen.withOpacity(0.35),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
              ),
              onPressed: _scanning ? null : (hasPhoto ? _reset : () => _pick(ImageSource.camera)),
              icon: Icon(hasPhoto ? Icons.delete_outline_rounded : Icons.camera_alt_rounded, size: 20),
              label: Text(hasPhoto ? 'Delete photo' : 'Scan body',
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
      _saveCard(r),
      const SizedBox(height: 14),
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

  // ======================= SAVE TO PROFILE =======================

  Future<void> _saveScan(BodyReport r) async {
    final bytes = _bytes;
    if (bytes == null || _savingScan || _scanSaved) return;
    setState(() => _savingScan = true);
    try {
      await FitnessStore.instance.saveScan(r, bytes);
      if (mounted) setState(() => _scanSaved = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.redAccent,
          content: Text('Could not save this scan: ${e.toString().replaceFirst('Exception: ', '')}'),
        ));
      }
    } finally {
      if (mounted) setState(() => _savingScan = false);
    }
  }

  void _openPlan() =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlanScreen()));

  Widget _saveCard(BodyReport r) {
    final saved = _scanSaved;
    return GlassCard(
      tint: kGreen,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Row(
        children: [
          Icon(saved ? Icons.verified_rounded : Icons.bookmark_add_rounded, color: kGreen, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(saved ? 'Saved to your profile' : 'Save this scan',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  saved
                      ? 'Now let the AI build your diet and workout plan from it.'
                      : 'Keep it on your profile so the AI can plan your food and exercise.',
                  style: const TextStyle(color: Colors.white60, fontSize: 12.5, height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 40,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                foregroundColor: Colors.black,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: _savingScan ? null : (saved ? _openPlan : () => _saveScan(r)),
              child: _savingScan
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : Text(saved ? 'My plan' : 'Save',
                      style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _segmented(BodyReport r) {
    final labels = ['Overview', 'Posture (${r.issues.length})', 'Workout (${r.exercises.length})'];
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
    final progress = _progressCard(r);
    return Column(
      children: [
        if (progress != null) ...[
          progress,
          const SizedBox(height: 12),
        ],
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

  // ---- Workout: exercises with coach videos ----
  Widget _exerciseList(BodyReport r) {
    if (r.exercises.isEmpty) {
      return GlassCard(
        child: const Text('No exercises suggested for this photo.', style: TextStyle(color: Colors.white70)),
      );
    }
    return Column(
      children: [
        GlassCard(
          tint: const Color(0xFFFF0033),
          opacity: 0.08,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(color: Color(0xFFFF0033), shape: BoxShape.circle),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your routine: ${r.exercises.length} moves',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    const Text('Picked for your body. Tap "Watch" for a coach video on YouTube.',
                        style: TextStyle(fontSize: 12, color: Colors.white60, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < r.exercises.length; i++) ...[
          const SizedBox(height: 12),
          _exerciseCard(i, r.exercises[i]),
        ],
        const SizedBox(height: 12),
        GlassCard(
          onTap: _scanSaved ? _openPlan : () => _saveScan(r),
          tint: kGreen,
          child: Row(
            children: [
              const Icon(Icons.calendar_month_rounded, color: kGreen),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _scanSaved
                      ? 'Open My AI Plan to get these in a weekly schedule with reminders'
                      : 'Save this scan so the AI puts these into your weekly plan',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.35),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            ],
          ),
        ),
      ],
    );
  }

  Color _levelColor(String l) => l == 'hard' ? Colors.redAccent : (l == 'medium' ? kOrange : kGreen);

  Widget _exerciseCard(int i, ExerciseTip e) {
    return GlassCard(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [kGreen, kGreen.withOpacity(0.55)]),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text('${i + 1}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.black)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (e.sets.isNotEmpty) _chip(e.sets, kGreen),
                        if (e.target.isNotEmpty) _chip(e.target, kOrange),
                        if (e.level.isNotEmpty) _chip(_cap(e.level), _levelColor(e.level)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (e.why.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(e.why, style: const TextStyle(fontSize: 12.5, color: Colors.white70, height: 1.4)),
          ],
          if (e.how.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.tips_and_updates_rounded, size: 15, color: kGreen),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(e.how, style: const TextStyle(fontSize: 12.5, color: Colors.white, height: 1.35)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => openExerciseVideo(e.name, e.videoQuery),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.35),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF0033),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Watch how to do it',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                        Text(
                          e.videoQuery.isNotEmpty ? e.videoQuery : '${e.name} proper form tutorial',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.open_in_new_rounded, size: 16, color: Colors.white54),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Progress against the last saved scan ----
  Widget? _progressCard(BodyReport r) {
    final last = FitnessStore.instance.latestScan;
    if (last == null || _scanSaved) return null;
    Widget delta(String label, int before, int now) {
      final d = now - before;
      final c = d > 0 ? kGreen : (d < 0 ? Colors.redAccent : Colors.white60);
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.white54)),
            const SizedBox(height: 4),
            Row(
              children: [
                Text('$before → $now', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(width: 6),
                Text(d > 0 ? '+$d' : '$d', style: TextStyle(color: c, fontWeight: FontWeight.w900)),
              ],
            ),
          ],
        ),
      );
    }

    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up_rounded, color: kGreen, size: 20),
              const SizedBox(width: 8),
              Text('Since your scan on ${last.time.day} ${m[last.time.month - 1]}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              delta('Posture', last.report.score, r.score),
              if (r.overall > 0 && last.report.overall > 0) delta('Overall', last.report.overall, r.overall),
            ],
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
      ..color = kGreen.withOpacity(0.55);
    final fill = Paint()..color = kGreen.withOpacity(0.06);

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

/// The scan room behind the pod: dark gym glow, light beams, neon lines,
/// a perspective floor and slowly rising particles.
class _ChamberPainter extends CustomPainter {
  _ChamberPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A0F0B), Color(0xFF111A13), Color(0xFF0E120F)],
          stops: [0, 0.45, 1],
        ).createShader(rect),
    );
    // Green glow behind the pod
    final g1 = Rect.fromCircle(center: Offset(w / 2, h * 0.30), radius: w * 0.75);
    canvas.drawCircle(g1.center, w * 0.75,
        Paint()..shader = RadialGradient(colors: [kGreen.withOpacity(0.20), Colors.transparent]).createShader(g1));
    // Warm glow low right
    final g2 = Rect.fromCircle(center: Offset(w * 0.95, h * 0.78), radius: w * 0.6);
    canvas.drawCircle(g2.center, w * 0.6,
        Paint()..shader = RadialGradient(colors: [kOrange.withOpacity(0.10), Colors.transparent]).createShader(g2));
    // Wall slats
    final slat = Paint()..color = Colors.white.withOpacity(0.025);
    for (var x = 0.0; x < w; x += 26) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 12, h * 0.62), slat);
    }
    // Neon strips like a gym wall
    for (final y in [h * 0.14, h * 0.60]) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, w, 2),
        Paint()
          ..color = kGreen.withOpacity(0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawRect(Rect.fromLTWH(0, y, w, 1), Paint()..color = kGreen.withOpacity(0.8));
    }
    // Light beams from the ceiling
    for (var i = 0; i < 3; i++) {
      final cx = w * (0.2 + 0.3 * i);
      final sway = math.sin((t + i / 3) * 2 * math.pi) * 6;
      final path = Path()
        ..moveTo(cx - 10 + sway, 0)
        ..lineTo(cx + 10 + sway, 0)
        ..lineTo(cx + 70, h * 0.62)
        ..lineTo(cx - 70, h * 0.62)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withOpacity(0.06), Colors.transparent],
          ).createShader(Rect.fromLTWH(cx - 70, 0, 140, h * 0.62)),
      );
    }
    // Perspective floor grid
    final horizon = h * 0.62;
    final grid = Paint()
      ..color = kGreen.withOpacity(0.07)
      ..strokeWidth = 1;
    for (var i = -10; i <= 10; i++) {
      canvas.drawLine(Offset(w / 2 + i * 12, horizon), Offset(w / 2 + i * w * 0.22, h), grid);
    }
    for (var j = 1; j <= 8; j++) {
      final y = horizon + (h - horizon) * math.pow(j / 8, 1.8).toDouble();
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    // Rising particles
    final dot = Paint();
    for (var i = 0; i < 26; i++) {
      final seed = (i * 0.6180339) % 1.0;
      final x = w * ((i * 0.37 + seed) % 1.0);
      final y = h * (1 - ((t * 0.35 + seed * 1.7 + i * 0.09) % 1.0));
      dot.color = (i % 4 == 0 ? kOrange : kGreen).withOpacity(0.10 + 0.25 * ((i % 5) / 5));
      canvas.drawCircle(Offset(x, y), 1.2 + (i % 3) * 0.6, dot);
    }
  }

  @override
  bool shouldRepaint(_ChamberPainter old) => old.t != t;
}

/// Neon rim that glows around the pod, plus four corner brackets.
class _PodFramePainter extends CustomPainter {
  _PodFramePainter(this.t, this.active);
  final double t;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(4);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(38));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 3 : 2.2
        ..shader = SweepGradient(
          transform: GradientRotation(t * 2 * math.pi),
          colors: [
            kGreen.withOpacity(0.9),
            kGreen.withOpacity(0.08),
            kOrange.withOpacity(0.5),
            kGreen.withOpacity(0.08),
            kGreen.withOpacity(0.9),
          ],
        ).createShader(rect),
    );
    final pulse = active ? 0.6 + 0.4 * math.sin(t * 4 * math.pi).abs() : 0.85;
    final b = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = kGreen.withOpacity(pulse);
    const len = 26.0, inset = 14.0;
    final l = rect.left + inset, r = rect.right - inset, tp = rect.top + inset, bt = rect.bottom - inset;
    for (final c in [
      [Offset(l, tp + len), Offset(l, tp), Offset(l + len, tp)],
      [Offset(r - len, tp), Offset(r, tp), Offset(r, tp + len)],
      [Offset(l, bt - len), Offset(l, bt), Offset(l + len, bt)],
      [Offset(r - len, bt), Offset(r, bt), Offset(r, bt - len)],
    ]) {
      canvas.drawPath(
          Path()
            ..moveTo(c[0].dx, c[0].dy)
            ..lineTo(c[1].dx, c[1].dy)
            ..lineTo(c[2].dx, c[2].dy),
          b);
    }
  }

  @override
  bool shouldRepaint(_PodFramePainter old) => old.t != t || old.active != active;
}

/// Glowing round platform under the pod with a turning dashed ring.
class _PlatformPainter extends CustomPainter {
  _PlatformPainter(this.t, this.active);
  final double t;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = Rect.fromCenter(center: c, width: size.width, height: size.height);
    final inner = Rect.fromCenter(center: c, width: size.width * 0.78, height: size.height * 0.66);
    canvas.drawOval(
      outer,
      Paint()
        ..shader = RadialGradient(colors: [kGreen.withOpacity(active ? 0.45 : 0.28), Colors.transparent])
            .createShader(outer),
    );
    canvas.drawOval(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = kGreen.withOpacity(0.8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    const dashes = 40;
    const step = 2 * math.pi / dashes;
    final rot = t * 2 * math.pi * (active ? 1 : 0.25);
    final dp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = kGreen.withOpacity(0.55);
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(outer.deflate(4), rot + i * step, step * 0.45, false, dp);
    }
  }

  @override
  bool shouldRepaint(_PlatformPainter old) => old.t != t || old.active != active;
}
