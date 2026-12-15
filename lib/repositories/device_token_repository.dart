import '../services/firestore_service.dart';
import '../utils/constants.dart';

/// Stores each device's FCM token so a server can target one user.
class DeviceTokenRepository {
  DeviceTokenRepository(this.service);

  final FirestoreService service;

  Future<void> save({required String uid, required String token}) {
    return service.set(Collections.deviceTokens, uid, {
      'token': token,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }
}
