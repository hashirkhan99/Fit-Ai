import 'package:get/get.dart';
import '../controllers/announcement_controller.dart';
import '../controllers/challenge_controller.dart';
import '../controllers/notification_controller.dart';
import '../controllers/schedule_controller.dart';
import '../repositories/announcement_repository.dart';
import '../repositories/challenge_repository.dart';
import '../repositories/device_token_repository.dart';
import '../repositories/schedule_repository.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';

/// Wires the layers together (dependency injection):
///   service -> repository -> controller.
/// Views then just call Get.find<Controller>().
class HubBinding extends Bindings {
  @override
  void dependencies() {
    if (Get.isRegistered<NotificationController>()) return;

    final firestore = Get.put(FirestoreService(), permanent: true);
    final push = Get.put(NotificationService(), permanent: true);
    String uid() => AuthService.currentUid;

    final notifications = Get.put(
      NotificationController(push, DeviceTokenRepository(firestore), uid),
      permanent: true,
    );
    Get.put(
      ChallengeController(ChallengeRepository(firestore), notifications, uid),
      permanent: true,
    );
    Get.put(
      AnnouncementController(AnnouncementRepository(firestore), notifications, uid),
      permanent: true,
    );
    Get.put(
      ScheduleController(ScheduleRepository(firestore), notifications, uid),
      permanent: true,
    );
  }

  /// Stop every listener on logout so the next user starts clean.
  static void dispose() {
    Get.delete<ChallengeController>(force: true);
    Get.delete<AnnouncementController>(force: true);
    Get.delete<ScheduleController>(force: true);
    Get.delete<NotificationController>(force: true);
    Get.delete<NotificationService>(force: true);
    Get.delete<FirestoreService>(force: true);
  }
}
