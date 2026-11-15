import 'package:flutter/material.dart';
import '../services/meal_store.dart';
import '../services/social_service.dart';
import '../widgets/glass_widgets.dart';

/// Opens the viewer for one person's stories (oldest first).
Future<void> openStories(
  BuildContext context,
  List<Story> stories, {
  required void Function(String id) onSeen,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => StoryViewer(stories: stories, onSeen: onSeen),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    ),
  );
}

class StoryViewer extends StatefulWidget {
  const StoryViewer({super.key, required this.stories, required this.onSeen});
  final List<Story> stories;
  final void Function(String id) onSeen;

  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) _next();
    });

  int _i = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _start() {
    widget.onSeen(widget.stories[_i].id);
    _c
      ..reset()
      ..forward();
  }

  void _next() {
    if (_i < widget.stories.length - 1) {
      setState(() => _i++);
      _start();
    } else if (mounted) {
      Navigator.pop(context);
    }
  }

  void _prev() {
    if (_i > 0) {
      setState(() => _i--);
      _start();
    } else {
      _c
        ..reset()
        ..forward();
    }
  }

  Future<void> _delete() async {
    final story = widget.stories[_i];
    _c.stop();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1E1C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Delete story?', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await SocialService.deleteStory(story.id);
      } catch (_) {}
      if (mounted) Navigator.pop(context);
    } else if (mounted) {
      _c.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.stories[_i];
    final mine = story.uid == MealStore.instance.uid;
    final width = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => d.globalPosition.dx < width / 3 ? _prev() : _next(),
        onLongPressStart: (_) => _c.stop(),
        onLongPressEnd: (_) => _c.forward(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (story.image != null)
              Image.memory(story.image!, fit: BoxFit.cover, gaplessPlayback: true)
            else
              const ColoredBox(color: Color(0xFF1B1E1C)),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.6),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withOpacity(0.65),
                  ],
                  stops: const [0, 0.25, 0.7, 1],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Column(
                  children: [
                    // Progress bars
                    Row(
                      children: [
                        for (var j = 0; j < widget.stories.length; j++)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(right: j == widget.stories.length - 1 ? 0 : 4),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: j == _i
                                    ? AnimatedBuilder(
                                        animation: _c,
                                        builder: (_, __) => LinearProgressIndicator(
                                          value: _c.value,
                                          minHeight: 3,
                                          backgroundColor: Colors.white24,
                                          valueColor:
                                              const AlwaysStoppedAnimation<Color>(Colors.white),
                                        ),
                                      )
                                    : LinearProgressIndicator(
                                        value: j < _i ? 1 : 0,
                                        minHeight: 3,
                                        backgroundColor: Colors.white24,
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: kGreen.withOpacity(0.25),
                          backgroundImage:
                              story.avatar != null ? MemoryImage(story.avatar!) : null,
                          child: story.avatar == null
                              ? Text(story.name.isEmpty ? '?' : story.name[0].toUpperCase(),
                                  style: const TextStyle(
                                      color: kGreen, fontWeight: FontWeight.w900))
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Text(story.name,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        const SizedBox(width: 8),
                        Text(timeAgo(story.createdAt),
                            style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        const Spacer(),
                        if (mine)
                          IconButton(
                            onPressed: _delete,
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                          ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (story.caption.isNotEmpty)
              Positioned(
                left: 20,
                right: 20,
                bottom: 40,
                child: SafeArea(
                  top: false,
                  child: Text(
                    story.caption,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
