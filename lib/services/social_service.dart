import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'meal_store.dart';

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}

// Decoded photos are cached so the feed does not flicker on every update.
final Map<String, Uint8List> _cache = {};

Uint8List? _bytes(String key, dynamic b64) {
  if (b64 is! String || b64.isEmpty) return null;
  final hit = _cache[key];
  if (hit != null) return hit;
  try {
    final b = base64Decode(b64);
    _cache[key] = b;
    return b;
  } catch (_) {
    return null;
  }
}

DateTime _time(dynamic t) => t is Timestamp ? t.toDate() : DateTime.now();

class Post {
  Post({
    required this.id,
    required this.uid,
    required this.name,
    required this.caption,
    required this.createdAt,
    required this.likes,
    required this.commentCount,
    this.avatar,
    this.image,
    this.kcal,
  });

  final String id, uid, name, caption;
  final DateTime createdAt;
  final List<String> likes;
  final int commentCount;
  final Uint8List? avatar, image;
  final int? kcal;

  factory Post.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Post(
      id: doc.id,
      uid: (d['uid'] ?? '').toString(),
      name: (d['name'] ?? 'Fitai user').toString(),
      caption: (d['caption'] ?? '').toString(),
      createdAt: _time(d['createdAt']),
      likes: d['likedBy'] is List ? List<String>.from(d['likedBy'] as List) : <String>[],
      commentCount: (d['commentCount'] is num) ? (d['commentCount'] as num).toInt() : 0,
      avatar: _bytes('${doc.id}:a', d['avatar']),
      image: _bytes('${doc.id}:i', d['image']),
      kcal: d['kcal'] is num ? (d['kcal'] as num).toInt() : null,
    );
  }
}

class Story {
  Story({
    required this.id,
    required this.uid,
    required this.name,
    required this.caption,
    required this.createdAt,
    this.avatar,
    this.image,
  });

  final String id, uid, name, caption;
  final DateTime createdAt;
  final Uint8List? avatar, image;

  factory Story.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Story(
      id: doc.id,
      uid: (d['uid'] ?? '').toString(),
      name: (d['name'] ?? 'Fitai user').toString(),
      caption: (d['caption'] ?? '').toString(),
      createdAt: _time(d['createdAt']),
      avatar: _bytes('${doc.id}:a', d['avatar']),
      image: _bytes('${doc.id}:i', d['image']),
    );
  }
}

class Comment {
  Comment({
    required this.id,
    required this.uid,
    required this.name,
    required this.text,
    required this.createdAt,
  });

  final String id, uid, name, text;
  final DateTime createdAt;

  factory Comment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Comment(
      id: doc.id,
      uid: (d['uid'] ?? '').toString(),
      name: (d['name'] ?? 'Fitai user').toString(),
      text: (d['text'] ?? '').toString(),
      createdAt: _time(d['createdAt']),
    );
  }
}

/// Posts, stories, likes and comments, stored in Cloud Firestore.
///
///   posts/{postId}                  uid, name, avatar, image, caption, kcal, createdAt, likedBy[], commentCount
///   posts/{postId}/comments/{id}    uid, name, text, createdAt
///   stories/{storyId}               uid, name, avatar, image, caption, createdAt   (shown for 24 hours)
class SocialService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  // ---------------- Streams ----------------

  static Stream<List<Post>> posts() => _db
      .collection('posts')
      .orderBy('createdAt', descending: true)
      .limit(30)
      .snapshots()
      .map((s) => s.docs.map(Post.fromDoc).toList());

  static Stream<List<Story>> stories() => _db
      .collection('stories')
      .where('createdAt',
          isGreaterThan:
              Timestamp.fromDate(DateTime.now().subtract(const Duration(hours: 24))))
      .orderBy('createdAt', descending: true)
      .limit(80)
      .snapshots()
      .map((s) => s.docs.map(Story.fromDoc).toList());

  static Stream<List<Comment>> comments(String postId) => _db
      .collection('posts')
      .doc(postId)
      .collection('comments')
      .orderBy('createdAt')
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(Comment.fromDoc).toList());

  // ---------------- Helpers ----------------

  static String get _uid {
    final uid = MealStore.instance.uid;
    if (uid == null) throw Exception('Please sign in first.');
    return uid;
  }

  static String get _name {
    final n = MealStore.instance.profile.name.trim();
    return n.isEmpty ? 'Fitai user' : n;
  }

  static Map<String, dynamic> _author() => {
        'uid': _uid,
        'name': _name,
        if (MealStore.instance.avatarSmall != null) 'avatar': MealStore.instance.avatarSmall,
      };

  static String _encode(Uint8List img) {
    final b64 = base64Encode(img);
    if (b64.length > 900000) {
      throw Exception('That photo is too large. Choose a smaller one.');
    }
    return b64;
  }

  // ---------------- Actions ----------------

  static Future<void> createPost({
    required Uint8List image,
    String caption = '',
    Meal? meal,
  }) async {
    await _db.collection('posts').add({
      ..._author(),
      'image': _encode(image),
      'caption': caption.trim(),
      if (meal != null) 'kcal': meal.calories,
      if (meal != null) 'verdict': meal.verdict,
      'createdAt': Timestamp.now(),
      'likedBy': <String>[],
      'commentCount': 0,
    });
  }

  static Future<void> createStory({
    required Uint8List image,
    String caption = '',
  }) async {
    await _db.collection('stories').add({
      ..._author(),
      'image': _encode(image),
      'caption': caption.trim(),
      'createdAt': Timestamp.now(),
    });
  }

  static Future<void> toggleLike(Post p) {
    final uid = _uid;
    return _db.collection('posts').doc(p.id).update({
      'likedBy': p.likes.contains(uid)
          ? FieldValue.arrayRemove([uid])
          : FieldValue.arrayUnion([uid]),
    });
  }

  static Future<void> addComment(Post p, String text) {
    final postRef = _db.collection('posts').doc(p.id);
    final batch = _db.batch();
    batch.set(postRef.collection('comments').doc(), {
      'uid': _uid,
      'name': _name,
      'text': text.trim(),
      'createdAt': Timestamp.now(),
    });
    batch.update(postRef, {'commentCount': FieldValue.increment(1)});
    return batch.commit();
  }

  static Future<void> deletePost(String id) => _db.collection('posts').doc(id).delete();

  static Future<void> deleteStory(String id) => _db.collection('stories').doc(id).delete();
}
