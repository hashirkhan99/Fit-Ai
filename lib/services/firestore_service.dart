import 'package:cloud_firestore/cloud_firestore.dart';

/// The only class in the hub module that talks to Cloud Firestore.
/// Repositories call it with a collection name; nothing above this layer
/// imports cloud_firestore for queries.
class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Live stream of a collection. Firestore pushes a new snapshot every time
  /// any document is added, edited or removed, on any device.
  Stream<QuerySnapshot<Map<String, dynamic>>> watch(
    String collection, {
    String? orderBy,
    bool descending = false,
  }) {
    Query<Map<String, dynamic>> query = _db.collection(collection);
    if (orderBy != null) query = query.orderBy(orderBy, descending: descending);
    return query.snapshots();
  }

  Future<String> add(String collection, Map<String, dynamic> data) async {
    final ref = await _db.collection(collection).add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> update(String collection, String id, Map<String, dynamic> data) {
    return _db.collection(collection).doc(id).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> set(String collection, String id, Map<String, dynamic> data) {
    return _db.collection(collection).doc(id).set(data, SetOptions(merge: true));
  }

  Future<void> delete(String collection, String id) {
    return _db.collection(collection).doc(id).delete();
  }
}
