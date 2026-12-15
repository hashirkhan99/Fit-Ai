import 'dart:async';
import 'package:get/get.dart';
import '../models/hub_record.dart';
import '../repositories/base_repository.dart';
import '../services/notification_service.dart';
import 'notification_controller.dart';

/// Business logic shared by challenges, announcements and workout sessions:
/// keeps a live list, saves, deletes, and turns other people's changes
/// into notifications. Views only read the Rx fields and call the methods.
abstract class CrudController<T extends HubRecord> extends GetxController {
  CrudController(this.repository, this.notifications, this.currentUid);

  final BaseRepository<T> repository;
  final NotificationController notifications;
  final String Function() currentUid;

  final items = <T>[].obs;
  final isLoading = true.obs;
  final isSaving = false.obs;
  final error = RxnString();

  StreamSubscription<RecordSnapshot<T>>? _sub;

  /// While this device is saving or deleting, Firestore echoes our own write
  /// back (first locally, then again when the server confirms it). Changes
  /// that arrive before this moment are ours, so we do not notify ourselves.
  DateTime _quietUntil = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void onInit() {
    super.onInit();
    listen();
  }

  /// (Re)attach the real-time listener.
  void listen() {
    _sub?.cancel();
    isLoading.value = true;
    error.value = null;
    _sub = repository.watchAll().listen(
      _onSnapshot,
      onError: (Object e) {
        isLoading.value = false;
        error.value = _friendly(e);
      },
    );
  }

  void _onSnapshot(RecordSnapshot<T> snap) {
    items.assignAll(sorted(snap.records));
    isLoading.value = false;
    error.value = null;
    if (snap.isFirst) return; // initial load is not news

    if (DateTime.now().isBefore(_quietUntil)) return; // our own write
    for (final change in snap.changes) {
      if (change.kind == ChangeKind.added && ownerOf(change.record) == currentUid()) {
        continue;
      }
      final message = describe(change);
      if (message != null) notifications.announce(message);
    }
  }

  /// Override to order the list on the device (default: Firestore's order).
  List<T> sorted(List<T> list) => list;

  /// Who created this record.
  String ownerOf(T record);

  /// The notification text for a change, or null to stay silent.
  PushMessage? describe(RecordChange<T> change);

  /// Creates the record when it has no id, otherwise updates it.
  /// Returns true on success; on failure [error] holds the reason.
  Future<bool> save(T record) async {
    isSaving.value = true;
    _markOwnWrite();
    try {
      if (record.id == null) {
        await repository.create(record);
      } else {
        await repository.update(record);
      }
      _markOwnWrite();
      return true;
    } catch (e) {
      error.value = _friendly(e);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> remove(T record) async {
    final id = record.id;
    if (id == null) return false;
    try {
      _markOwnWrite();
      await repository.delete(id);
      _markOwnWrite();
      return true;
    } catch (e) {
      error.value = _friendly(e);
      return false;
    }
  }

  void _markOwnWrite() {
    _quietUntil = DateTime.now().add(const Duration(seconds: 3));
  }

  String _friendly(Object e) {
    final text = e.toString();
    if (text.contains('permission-denied')) {
      return 'Firestore refused access. Check the security rules for this collection.';
    }
    if (text.contains('unavailable')) return 'No internet connection.';
    return text;
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }
}
