import '../models/hub_record.dart';
import '../services/firestore_service.dart';

/// What happened to a record, as reported by Firestore's change feed.
enum ChangeKind { added, modified, removed }

class RecordChange<T> {
  const RecordChange(this.kind, this.record);
  final ChangeKind kind;
  final T record;
}

/// One live update: the full list plus what changed since the last one.
class RecordSnapshot<T> {
  const RecordSnapshot(this.records, this.changes, {required this.isFirst});
  final List<T> records;
  final List<RecordChange<T>> changes;

  /// The first snapshot is the initial load, not news.
  final bool isFirst;
}

/// CRUD for one Firestore collection, in terms of models instead of maps.
/// Controllers depend on this, never on Firestore directly.
abstract class BaseRepository<T extends HubRecord> {
  BaseRepository(this.service);

  final FirestoreService service;

  String get collection;
  String? get orderBy => null;
  bool get descending => false;

  T fromMap(String id, Map<String, dynamic> map);

  Stream<RecordSnapshot<T>> watchAll() {
    var first = true;
    return service
        .watch(collection, orderBy: orderBy, descending: descending)
        .map((snap) {
      final records = snap.docs.map((d) => fromMap(d.id, d.data())).toList();
      final changes = <RecordChange<T>>[];
      for (final c in snap.docChanges) {
        final data = c.doc.data();
        if (data == null) continue;
        changes.add(RecordChange(
          ChangeKind.values.byName(c.type.name),
          fromMap(c.doc.id, data),
        ));
      }
      final result = RecordSnapshot(records, changes, isFirst: first);
      first = false;
      return result;
    });
  }

  Future<String> create(T record) => service.add(collection, record.toMap());

  Future<void> update(T record) =>
      service.update(collection, record.id!, record.toMap());

  Future<void> delete(String id) => service.delete(collection, id);
}
