import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../firebase_options.dart';
import '../utils/constants.dart';

/// Runs in its own isolate when a push arrives while the app is closed or in
/// the background. Messages that carry a `notification` block are drawn by
/// Android itself, so there is nothing to do here beyond waking Firebase.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? null
        : DefaultFirebaseOptions.currentPlatform,
  );
}

/// A push or alert in a form the rest of the app can use without importing
/// firebase_messaging.
class PushMessage {
  const PushMessage({required this.title, required this.body, this.type = ''});
  final String title;
  final String body;
  final String type; // challenge | announcement | schedule
}

/// Wraps Firebase Cloud Messaging and the local notification tray.
/// This is the only file that imports either plugin.
class NotificationService {
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  final _messages = StreamController<PushMessage>.broadcast();
  bool _ready = false;
  int _nextId = 0;

  /// Pushes received while the app is open.
  Stream<PushMessage> get messages => _messages.stream;

  /// Fires whenever FCM gives this device a new token.
  Stream<String> get onTokenRefresh => _fcm.onTokenRefresh;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Asks for permission, prepares the tray channel, joins the hub topic
  /// and starts listening. Returns this device's FCM token (null if denied
  /// or unsupported on this platform).
  Future<String?> init() async {
    if (!_supported || _ready) return null;
    _ready = true;

    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          kChannelId,
          kChannelName,
          description: 'Challenges, announcements and workout timings',
          importance: Importance.high,
        ));

    // Android 13+ and iOS show the system permission dialog here.
    final settings = await _fcm.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return null;

    // FCM does not draw a banner while the app is in the foreground,
    // so we draw one ourselves through the local plugin.
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n == null) return;
      final msg = PushMessage(
        title: n.title ?? 'FitAi update',
        body: n.body ?? '',
        type: m.data['type'] as String? ?? '',
      );
      _messages.add(msg);
      showLocal(msg);
    });

    await _fcm.subscribeToTopic(kHubTopic);
    return _fcm.getToken();
  }

  /// Puts a notification in the system tray.
  Future<void> showLocal(PushMessage msg) async {
    if (!_supported || !_ready) return;
    await _local.show(
      id: _nextId++,
      title: msg.title,
      body: msg.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          kChannelId,
          kChannelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: msg.type,
    );
  }
}
