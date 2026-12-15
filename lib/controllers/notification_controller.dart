import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../repositories/device_token_repository.dart';
import '../services/notification_service.dart';

/// One row in the in-app notification list.
class InboxItem {
  InboxItem(this.message) : receivedAt = DateTime.now();
  final PushMessage message;
  final DateTime receivedAt;
}

/// Owns everything about notifications that is not drawing: starting FCM,
/// saving the device token, and keeping the in-app inbox.
class NotificationController extends GetxController {
  NotificationController(this._service, this._tokens, this._currentUid);

  final NotificationService _service;
  final DeviceTokenRepository _tokens;
  final String Function() _currentUid;

  final inbox = <InboxItem>[].obs;
  final unread = 0.obs;
  final _subs = <StreamSubscription>[];

  @override
  void onInit() {
    super.onInit();
    _start();
  }

  Future<void> _start() async {
    try {
      final token = await _service.init();
      if (token != null) await _saveToken(token);
      _subs.add(_service.onTokenRefresh.listen(_saveToken));
      _subs.add(_service.messages.listen(_remember));
    } catch (e) {
      // Notifications are an extra: the hub still works without them.
      debugPrint('Notifications unavailable: $e');
    }
  }

  Future<void> _saveToken(String token) async {
    final uid = _currentUid();
    if (uid.isEmpty) return;
    try {
      await _tokens.save(uid: uid, token: token);
    } catch (e) {
      debugPrint('Could not save FCM token: $e');
    }
  }

  void _remember(PushMessage m) {
    inbox.insert(0, InboxItem(m));
    unread.value++;
  }

  /// Called by the data controllers when Firestore reports a change made by
  /// someone else: adds it to the inbox and shows it in the system tray.
  void announce(PushMessage m) {
    _remember(m);
    _service.showLocal(m);
  }

  void markAllRead() => unread.value = 0;

  @override
  void onClose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.onClose();
  }
}
