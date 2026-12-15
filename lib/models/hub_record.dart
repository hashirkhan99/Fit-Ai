/// Anything the hub stores in Firestore: it has a document id and can
/// turn itself into a map. The generic repository and controller rely on this.
abstract class HubRecord {
  String? get id;
  Map<String, dynamic> toMap();
}
