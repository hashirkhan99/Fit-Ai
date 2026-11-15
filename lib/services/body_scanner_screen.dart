import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../widgets/glass_widgets.dart';

class BodyScannerScreen extends StatefulWidget {
  const BodyScannerScreen({super.key});

  @override
  State<BodyScannerScreen> createState() => _BodyScannerScreenState();
}

class _BodyScannerScreenState extends State<BodyScannerScreen>
    with SingleTickerProviderStateMixin {
  File? _imageFile;
  bool _isScanning = false;
  Map<String, dynamic>? _scanResults;

  final ImagePicker _picker = ImagePicker();

  late AnimationController _scanController;
  late Animation<double> _scanProgress;

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _scanProgress = Tween<double>(begin: -0.2, end: 1.2).animate(
      CurvedAnimation(parent: _scanController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _scanController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final pickedFile = await _picker.pickImage(
      source: source,
      maxWidth: 1080,
      imageQuality: 85,
    );
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _scanResults = null;
      });
      _startAnalysis();
    }
  }

  Future<void> _startAnalysis() async {
    setState(() => _isScanning = true);
    _scanController.repeat(reverse: true);

    // Simulating AI processing time
    await Future.delayed(const Duration(seconds: 4));

    _scanController.stop();

    if (mounted) {
      setState(() {
        _isScanning = false;
        _scanResults = {
          'postureScore': '84%',
          'verdict': 'Shoulder imbalance & anterior pelvic tilt detected',
          'measurements': {
            'Anterior Tilt': 'Moderate (+3.5°)',
            'Shoulder Line': 'Slight Left Dip (-1.2cm)',
            'Chest & Thoracic': 'Mild Kyphosis detected',
            'Knee Alignment': 'Healthy',
          },
          'exercises': [
            {
              'name': 'Face Pulls & Rear Delt Flyes',
              'purpose': 'Corrects forward rounded shoulders and thoracic dip.',
              'specs': '3 sets x 15 reps (focused contraction)',
            },
            {
              'name': 'Hip Thrusts & Glute Bridges',
              'purpose': 'Strengthens posterior chain to fix anterior pelvic tilt.',
              'specs': '4 sets x 12 reps (controlled holding)',
            },
          ]
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: Stack(
        children: [
          // Cybernetic medical glow background (The "Room")
          const Positioned(
            left: -100,
            top: 50,
            child: GlowOrb(size: 350, color: Color(0xFF1E88E5)),
          ),
          const Positioned(
            right: -150,
            bottom: 80,
            child: GlowOrb(size: 400, color: Color(0xFF00ACC1)),
          ),

          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Header Panel
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        const GlassStarBadge(size: 46),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Health Monitor',
                                  style: TextStyle(
                                      fontSize: 18, fontWeight: FontWeight.w900)),
                              Text('Body scanning & Reshape engine',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.white60)),
                            ],
                          ),
                        ),
                        _topStatusBadge(),
                      ],
                    ),
                  ),
                ),

                // Privacy assurance & 3D Stage
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      const SizedBox(height: 12),
                      _encryptionBanner(),
                      const SizedBox(height: 16),
                      _holographicStage(),
                      const SizedBox(height: 20),
                      _buttonCluster(),
                      const SizedBox(height: 24),
                    ]),
                  ),
                ),

                // Results view
                if (_isScanning)
                  SliverToBoxAdapter(child: _scanningOverlay())
                else if (_scanResults != null) ...[
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _metricsTrio(),
                        const SizedBox(height: 24),
                        _sectionTitle('Anatomical Feedback', 'Based on posture geometry'),
                        const SizedBox(height: 12),
                        _geometryAnalysisCard(),
                        const SizedBox(height: 24),
                        _sectionTitle('Reshaping Workout Routine', 'Targeted biomechanics'),
                        const SizedBox(height: 12),
                        ...(_scanResults!['exercises'] as List).map((ex) => _exerciseCard(ex)),
                        const SizedBox(height: 120),
                      ]),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================= COMPONENT WIDGETS =======================

  Widget _topStatusBadge() {
    return GlassCard(
      radius: 16,
      blur: 8,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Colors.cyanAccent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          const Text('Dr FitAI v1.4',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _encryptionBanner() {
    return GlassCard(
      radius: 16,
      blur: 12,
      opacity: 0.12,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF00E5FF).withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.security, color: Color(0xFF00E5FF), size: 18),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'End-to-End Encrypted. Analyzed securely on device.',
              style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  // This creates the 3D cutout/pedestal effect
  Widget _holographicStage() {
    return GlassCard(
      radius: 36,
      blur: 20,
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(36),
        child: SizedBox(
          height: 480,
          child: Stack(
            fit: StackFit.expand,
            alignment: Alignment.bottomCenter,
            children: [
              // 3D Floor Pedestal
              Positioned(
                bottom: 20,
                child: Transform(
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.002) // Perspective distortion
                    ..rotateX(1.4), // Tilt flat to look like a floor
                  alignment: Alignment.center,
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.cyanAccent.withOpacity(0.4), width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.cyanAccent.withOpacity(0.3),
                          blurRadius: 30,
                          spreadRadius: 10,
                        ),
                      ],
                      gradient: RadialGradient(
                        colors: [Colors.cyanAccent.withOpacity(0.2), Colors.transparent],
                      ),
                    ),
                  ),
                ),
              ),

              // The Subject (Image)
              if (_imageFile != null)
                Positioned(
                  bottom: 40,
                  top: 20,
                  left: 20,
                  right: 20,
                  child: ShaderMask(
                    // Softens the edges of the photo so it fades into the dark room perfectly
                    shaderCallback: (rect) {
                      return const RadialGradient(
                        center: Alignment.center,
                        radius: 0.65,
                        colors: [Colors.black, Colors.black, Colors.transparent],
                        stops: [0.0, 0.7, 1.0],
                      ).createShader(rect);
                    },
                    blendMode: BlendMode.dstIn,
                    child: Image.file(
                      _imageFile!,
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomCenter,
                    ),
                  ),
                )
              else
              // Blueprint placeholder
                Center(
                  child: Opacity(
                    opacity: 0.6,
                    child: Image.network(
                      'https://images.unsplash.com/photo-1544367567-0f2fcb009e0b?q=80&w=1920&auto=format&fit=crop',
                      fit: BoxFit.contain,
                      color: Colors.blueAccent.withOpacity(0.3),
                      colorBlendMode: BlendMode.screen,
                      errorBuilder: (ctx, err, stack) => const Icon(
                        Icons.accessibility_new_rounded,
                        size: 260,
                        color: Colors.blueAccent,
                      ),
                    ),
                  ),
                ),

              // Cybernetic Scanning Laser Animation
              if (_isScanning)
                AnimatedBuilder(
                  animation: _scanProgress,
                  builder: (context, child) {
                    return Positioned(
                      top: 480 * _scanProgress.value,
                      left: 0,
                      right: 0,
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.cyanAccent,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.cyanAccent.withOpacity(0.8),
                              blurRadius: 12,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

              // Digital Tracking Nodes (Only show during scan or result)
              if (_isScanning || _scanResults != null) ...[
                _pointMarker(top: 120, left: 80, label: 'DELTOID_L'),
                _pointMarker(top: 130, right: 90, label: 'DELTOID_R'),
                _pointMarker(top: 260, left: 130, label: 'PELVIC_TILT'),
              ],

              // Empty state CTA
              if (_imageFile == null)
                Positioned(
                  bottom: 60,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.cyanAccent.withOpacity(0.2)),
                    ),
                    child: const Text(
                      'Step back and frame full body',
                      style: TextStyle(
                        color: Colors.cyan,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pointMarker({required double top, double? left, double? right, required String label}) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: Colors.cyanAccent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.cyanAccent.withOpacity(0.6),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.65),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.cyanAccent.withOpacity(0.3), width: 0.5),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.cyanAccent,
                fontSize: 8,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buttonCluster() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyanAccent,
                foregroundColor: Colors.black,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
              onPressed: _isScanning ? null : () => _pickImage(ImageSource.camera),
              icon: const Icon(Icons.camera_enhance_rounded, size: 20),
              label: const Text('Capture Shape',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        GlassCard(
          onTap: () => _pickImage(ImageSource.gallery),
          radius: 27,
          blur: 14,
          padding: const EdgeInsets.all(15),
          child: const Icon(Icons.photo_library_outlined, color: Colors.white, size: 22),
        ),
      ],
    );
  }

  Widget _scanningOverlay() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(strokeWidth: 3.5, color: Colors.cyanAccent),
              ),
              const SizedBox(height: 18),
              const Text('Mapping Skeletal Anatomy',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                'Analyzing posture & shape alignment metrics...',
                style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricsTrio() {
    final res = _scanResults!;
    return Row(
      children: [
        Expanded(child: _metricPill('Anatomical Integrity', res['postureScore'], Colors.blueAccent)),
        const SizedBox(width: 12),
        Expanded(child: _metricPill('Anatomical Shape', 'Holographic', Colors.cyanAccent)),
      ],
    );
  }

  Widget _metricPill(String label, String value, Color c) {
    return GlassCard(
      radius: 20,
      blur: 14,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.polyline_rounded, color: c, size: 16),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontSize: 10, color: Colors.white54, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w950, color: c)),
        ],
      ),
    );
  }

  Widget _geometryAnalysisCard() {
    final list = (_scanResults!['measurements'] as Map<String, dynamic>).entries.toList();

    return GlassCard(
      radius: 24,
      blur: 14,
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.analytics_outlined, color: Colors.cyanAccent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _scanResults!['verdict'],
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(list[i].key, style: const TextStyle(color: Colors.white60, fontSize: 13)),
                Text(list[i].value, style: const TextStyle(color: Colors.cyanAccent, fontSize: 13, fontWeight: FontWeight.w800)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _exerciseCard(dynamic ex) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: GlassCard(
        radius: 20,
        blur: 14,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blueAccent.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.fitness_center_rounded, color: Colors.blueAccent, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ex['name'], style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(ex['purpose'], style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.65), height: 1.3)),
                  const SizedBox(height: 8),
                  Text(ex['specs'], style: const TextStyle(fontSize: 11, color: Colors.cyanAccent, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.white38)),
      ],
    );
  }
}