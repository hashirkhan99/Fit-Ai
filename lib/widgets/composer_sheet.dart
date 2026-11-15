import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/meal_store.dart';
import '../services/social_service.dart';
import 'glass_widgets.dart';

enum ComposerMode { post, story }

Future<void> showComposer(BuildContext context, ComposerMode mode) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ComposerSheet(mode: mode),
  );
}

/// Create a post or a story: pick a photo, add a caption, share.
class ComposerSheet extends StatefulWidget {
  const ComposerSheet({super.key, required this.mode});
  final ComposerMode mode;

  @override
  State<ComposerSheet> createState() => _ComposerSheetState();
}

class _ComposerSheetState extends State<ComposerSheet> {
  final _caption = TextEditingController();
  Uint8List? _image;
  Meal? _meal;
  bool _busy = false;
  String? _error;

  bool get _story => widget.mode == ComposerMode.story;

  bool _isPicked(Meal m) => _meal != null && _meal!.time == m.time && _meal!.name == m.name;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final f = await ImagePicker().pickImage(
        source: source,
        maxWidth: _story ? 720 : 900,
        imageQuality: 65,
      );
      if (f == null) return;
      final bytes = await f.readAsBytes();
      if (mounted) setState(() {
        _image = bytes;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not open the photo: $e');
    }
  }

  Future<void> _submit() async {
    final img = _image ?? _meal?.imageBytes;
    if (img == null) {
      setState(() => _error = 'Add a photo first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final job = _story
          ? SocialService.createStory(image: img, caption: _caption.text)
          : SocialService.createPost(image: img, caption: _caption.text, meal: _meal);
      await job.timeout(const Duration(seconds: 15));
      if (mounted) Navigator.pop(context);
    } on TimeoutException {
      // Firestore keeps the write and sends it as soon as the network is back.
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Slow connection. It will be shared when you are back online.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _deco(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white38),
        filled: true,
        fillColor: Colors.white.withOpacity(0.06),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final preview = _image ?? _meal?.imageBytes;
    final meals = MealStore.instance.recent(4).where((m) => m.imageBytes != null).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF1B1E1C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(_story ? 'New story' : 'New post',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                const SizedBox(height: 2),
                Text(
                  _story
                      ? 'Stories disappear after 24 hours'
                      : 'Share a meal with the community',
                  style: const TextStyle(fontSize: 12, color: Colors.white38),
                ),
                const SizedBox(height: 14),

                // Photo area
                if (preview != null)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.memory(
                          preview,
                          height: _story ? 300 : 210,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _image = null;
                            _meal = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                                color: Colors.black54, shape: BoxShape.circle),
                            child: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                          child: _pickBox(Icons.photo_camera_rounded, 'Camera',
                              () => _pick(ImageSource.camera))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _pickBox(Icons.photo_library_rounded, 'Gallery',
                              () => _pick(ImageSource.gallery))),
                    ],
                  ),
                const SizedBox(height: 14),

                TextField(
                  controller: _caption,
                  maxLength: _story ? 120 : 280,
                  maxLines: 3,
                  minLines: 1,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _deco(_story ? 'Add a caption (optional)' : 'Write a caption...'),
                ),

                if (!_story && meals.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  const Text('Attach a scanned meal (shows its calories)',
                      style: TextStyle(fontSize: 12, color: Colors.white54)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final m in meals)
                        ChoiceChip(
                          label: Text('${m.name}  ${m.calories} kcal'),
                          selected: _isPicked(m),
                          selectedColor: kGreen.withOpacity(0.3),
                          backgroundColor: Colors.white.withOpacity(0.06),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            color: _isPicked(m) ? kGreen : Colors.white70,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (on) => setState(() => _meal = on ? m : null),
                        ),
                    ],
                  ),
                ],

                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kGreen,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                    ),
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 3, color: Colors.black),
                          )
                        : Text(_story ? 'Share story' : 'Post',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pickBox(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: kGreen),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
