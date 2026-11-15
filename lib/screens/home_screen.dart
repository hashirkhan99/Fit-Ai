import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../services/meal_store.dart';
import '../services/social_service.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/composer_sheet.dart';
import '../widgets/glass_widgets.dart';
import 'story_viewer.dart';

class CommunityFeedScreen extends StatefulWidget {
  const CommunityFeedScreen({super.key});

  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen> {
  static const _tabs = ['All', 'Mine', 'Popular'];

  late final Stream<List<Post>> _posts = SocialService.posts();
  late final Stream<List<Story>> _stories = SocialService.stories();
  final _query = TextEditingController();
  final Set<String> _seen = {};
  int _tab = 0;
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  // ======================= BUILD =======================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: AnimatedBuilder(
        animation: MealStore.instance,
        builder: (context, _) {
          final store = MealStore.instance;
          final top = MediaQuery.of(context).padding.top;

          return Stack(
            children: [
              const Positioned(
                  left: -130, top: -70, child: GlowOrb(size: 400, color: Color(0xFF2E7D32))),
              const Positioned(
                  right: -150, top: 280, child: GlowOrb(size: 400, color: Color(0xFF6B7F2A))),
              StreamBuilder<List<Post>>(
                stream: _posts,
                builder: (context, snap) {
                  return CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          children: [
                            SizedBox(height: top + 8),
                            _topBar(),
                            const SizedBox(height: 18),
                            _tabsRow(),
                            const SizedBox(height: 16),
                            _storiesRow(store),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                      ..._postSlivers(snap, store),
                      const SliverToBoxAdapter(child: SizedBox(height: 110)),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _postSlivers(AsyncSnapshot<List<Post>> snap, MealStore store) {
    if (snap.hasError) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'Could not load posts.\n${snap.error}\n\nCheck that your Firestore rules are published.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, height: 1.4),
            ),
          ),
        ),
      ];
    }
    if (!snap.hasData) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator(color: kGreen)),
          ),
        ),
      ];
    }

    var list = snap.data!.toList();
    if (_tab == 1) list = list.where((p) => p.uid == store.uid).toList();
    if (_tab == 2) {
      list.sort((a, b) {
        final c = b.likes.length.compareTo(a.likes.length);
        return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
      });
    }
    final q = _query.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((p) => p.caption.toLowerCase().contains(q) || p.name.toLowerCase().contains(q))
          .toList();
    }

    if (list.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 40, 32, 0),
            child: Column(
              children: [
                const Icon(Icons.restaurant_menu_rounded, size: 44, color: Colors.white24),
                const SizedBox(height: 12),
                Text(
                  q.isNotEmpty
                      ? 'No posts match your search.'
                      : (_tab == 1
                          ? 'You have not posted yet.'
                          : 'No posts yet. Be the first to share a meal!'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white54),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kGreen,
                    foregroundColor: Colors.black,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  ),
                  onPressed: () => showComposer(context, ComposerMode.post),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New post', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    return [
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, i) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: _postCard(list[i], store.uid),
          ),
          childCount: list.length,
        ),
      ),
    ];
  }

  // ======================= TOP BAR =======================

  Widget _topBar() {
    if (_searching) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: GlassCard(
                radius: 24,
                blur: 12,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, size: 20, color: Colors.white54),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _query,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 15),
                        decoration: const InputDecoration(
                          hintText: 'Search posts or people',
                          hintStyle: TextStyle(color: Colors.white38),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            _glassIcon(Icons.close_rounded, () {
              setState(() {
                _searching = false;
                _query.clear();
              });
            }),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _glassIcon(Icons.search_rounded, () => setState(() => _searching = true)),
          const Expanded(
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Feed', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Colors.white70),
                ],
              ),
            ),
          ),
          _glassIcon(Icons.add_rounded, _createMenu),
        ],
      ),
    );
  }

  Widget _glassIcon(IconData icon, VoidCallback onTap) {
    return GlassCard(
      onTap: onTap,
      radius: 22,
      blur: 12,
      padding: const EdgeInsets.all(10),
      child: Icon(icon, size: 20, color: Colors.white),
    );
  }

  void _createMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: Color(0xFF1B1E1C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              _menuTile(Icons.grid_view_rounded, 'New post', 'Share a meal with everyone', () {
                Navigator.pop(ctx);
                showComposer(context, ComposerMode.post);
              }),
              _menuTile(Icons.auto_awesome_rounded, 'New story', 'Disappears after 24 hours', () {
                Navigator.pop(ctx);
                showComposer(context, ComposerMode.story);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuTile(IconData icon, String title, String sub, VoidCallback onTap) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: kGreen.withOpacity(0.15), shape: BoxShape.circle),
        child: Icon(icon, color: kGreen, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 12)),
    );
  }

  // ======================= TABS =======================

  Widget _tabsRow() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: _tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 22),
        itemBuilder: (context, i) {
          final on = i == _tab;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _tab = i),
            child: Center(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  color: on ? Colors.white : Colors.white38,
                ),
                child: Text(_tabs[i]),
              ),
            ),
          );
        },
      ),
    );
  }

  // ======================= STORIES =======================

  Widget _storiesRow(MealStore store) {
    return SizedBox(
      height: 96,
      child: StreamBuilder<List<Story>>(
        stream: _stories,
        builder: (context, snap) {
          final cutoff = DateTime.now().subtract(const Duration(hours: 24));
          final all = (snap.data ?? const <Story>[]).where((s) => s.createdAt.isAfter(cutoff));

          // Group by person, oldest story first.
          final byUser = <String, List<Story>>{};
          for (final s in all.toList().reversed) {
            (byUser[s.uid] ??= []).add(s);
          }
          final mine = byUser.remove(store.uid) ?? <Story>[];
          final others = byUser.values.toList()
            ..sort((a, b) => b.last.createdAt.compareTo(a.last.createdAt));

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: others.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              if (i == 0) {
                return _storyPill(
                  name: 'Your story',
                  avatar: store.profile.avatarBytes,
                  initial: store.profile.name,
                  photo: mine.isNotEmpty ? mine.last.image : null,
                  count: mine.length,
                  unseen: false,
                  showAdd: true,
                  onTap: () => mine.isEmpty
                      ? showComposer(context, ComposerMode.story)
                      : _open(mine),
                  onAdd: () => showComposer(context, ComposerMode.story),
                );
              }
              final g = others[i - 1];
              return _storyPill(
                name: g.last.name.split(' ').first,
                avatar: g.last.avatar,
                initial: g.last.name,
                photo: g.last.image,
                count: g.length,
                unseen: g.any((s) => !_seen.contains(s.id)),
                onTap: () => _open(g),
              );
            },
          );
        },
      ),
    );
  }

  void _open(List<Story> group) {
    openStories(context, group, onSeen: (id) => _seen.add(id)).then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _storyPill({
    required String name,
    required Uint8List? avatar,
    required String initial,
    required Uint8List? photo,
    required int count,
    required bool unseen,
    required VoidCallback onTap,
    bool showAdd = false,
    VoidCallback? onAdd,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: unseen ? kGreen : Colors.white24, width: 2),
                ),
                child: SizedBox(
                  width: 82,
                  height: 46,
                  child: Stack(
                    children: [
                      Positioned(left: 0, child: _circle(avatar, 46, initial: initial)),
                      Positioned(left: 34, child: _circle(photo, 46, ring: true, icon: true)),
                    ],
                  ),
                ),
              ),
              if (count > 0)
                Positioned(
                  right: -4,
                  top: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE53935),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: kBg, width: 1.5),
                    ),
                    child: Text('$count',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                  ),
                ),
              if (showAdd)
                Positioned(
                  left: -4,
                  bottom: -4,
                  child: GestureDetector(
                    onTap: onAdd,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: kGreen,
                        shape: BoxShape.circle,
                        border: Border.all(color: kBg, width: 2),
                      ),
                      child: const Icon(Icons.add_rounded, size: 14, color: Colors.black),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.white60)),
        ],
      ),
    );
  }

  Widget _circle(Uint8List? bytes, double size,
      {bool ring = false, String? initial, bool icon = false}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1B1E1C),
        border: ring ? Border.all(color: kBg, width: 2.5) : null,
        image: bytes == null
            ? null
            : DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
      ),
      child: bytes != null
          ? null
          : (icon
              ? const Icon(Icons.restaurant_rounded, size: 18, color: Colors.white38)
              : Text(
                  (initial == null || initial.trim().isEmpty) ? '?' : initial.trim()[0].toUpperCase(),
                  style: const TextStyle(
                      color: kGreen, fontWeight: FontWeight.w900, fontSize: 18),
                )),
    );
  }

  // ======================= POST CARD =======================

  Widget _postCard(Post p, String? me) {
    final liked = me != null && p.likes.contains(me);
    final mine = p.uid == me;

    return ClipRRect(
      borderRadius: BorderRadius.circular(36),
      child: SizedBox(
        height: 430,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (p.image != null)
              Image.memory(p.image!, fit: BoxFit.cover, gaplessPlayback: true)
            else
              Container(
                color: const Color(0xFF1B1E1C),
                child: const Icon(Icons.restaurant_rounded, size: 40, color: Colors.white24),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.55),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withOpacity(0.55),
                  ],
                  stops: const [0, 0.4, 0.65, 1],
                ),
              ),
            ),
            // Author row
            Positioned(
              left: 16,
              right: 12,
              top: 14,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: kGreen.withOpacity(0.25),
                    backgroundImage: p.avatar != null ? MemoryImage(p.avatar!) : null,
                    child: p.avatar == null
                        ? Text(p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                            style: const TextStyle(
                                color: kGreen, fontWeight: FontWeight.w900, fontSize: 13))
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(timeAgo(p.createdAt),
                            style: const TextStyle(fontSize: 11, color: Colors.white70)),
                      ],
                    ),
                  ),
                  if (p.kcal != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.verified_rounded, size: 13, color: kGreen),
                          const SizedBox(width: 4),
                          Text('${p.kcal} kcal',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  if (mine)
                    PopupMenuButton<String>(
                      color: const Color(0xFF1B1E1C),
                      icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
                      onSelected: (_) => _confirmDelete(p),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete post', style: TextStyle(color: Colors.redAccent)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (p.caption.isNotEmpty)
              Positioned(
                left: 18,
                right: 18,
                top: 68,
                child: Text(
                  p.caption,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -0.3,
                    shadows: [Shadow(color: Colors.black45, blurRadius: 10)],
                  ),
                ),
              ),
            // Comment bar + like
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Row(
                children: [
                  Expanded(
                    child: GlassCard(
                      onTap: () => showComments(context, p),
                      radius: 24,
                      blur: 14,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          const Icon(Icons.chat_bubble_outline_rounded,
                              size: 16, color: Colors.white70),
                          const SizedBox(width: 8),
                          Text(
                            p.commentCount == 0
                                ? 'Add comment'
                                : '${p.commentCount} comment${p.commentCount == 1 ? '' : 's'}',
                            style: const TextStyle(fontSize: 13, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GlassCard(
                    onTap: () => _like(p),
                    radius: 24,
                    blur: 14,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          size: 20,
                          color: liked ? Colors.redAccent : Colors.white,
                        ),
                        if (p.likes.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text('${p.likes.length}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _like(Post p) async {
    try {
      await SocialService.toggleLike(p);
    } catch (e) {
      _toast('Could not update your like.');
    }
  }

  Future<void> _confirmDelete(Post p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1E1C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Delete this post?', style: TextStyle(fontWeight: FontWeight.w900)),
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
    if (ok != true) return;
    try {
      await SocialService.deletePost(p.id);
    } catch (e) {
      _toast('Could not delete the post.');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(behavior: SnackBarBehavior.floating, content: Text(msg)),
    );
  }
}
