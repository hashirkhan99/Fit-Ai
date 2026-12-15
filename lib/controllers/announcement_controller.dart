import '../models/announcement_model.dart';
import '../repositories/base_repository.dart';
import '../services/notification_service.dart';
import 'crud_controller.dart';

class AnnouncementController extends CrudController<AnnouncementModel> {
  AnnouncementController(super.repository, super.notifications, super.currentUid);

  @override
  String ownerOf(AnnouncementModel record) => record.createdBy;

  @override
  PushMessage? describe(RecordChange<AnnouncementModel> change) {
    final a = change.record;
    if (change.kind == ChangeKind.removed) return null;
    return PushMessage(
      title: change.kind == ChangeKind.added
          ? 'Announcement: ${a.title}'
          : 'Announcement updated: ${a.title}',
      body: a.message,
      type: 'announcement',
    );
  }

  Future<bool> submit({
    AnnouncementModel? existing,
    required String title,
    required String topic,
    required String message,
  }) {
    return save(AnnouncementModel(
      id: existing?.id,
      title: title.trim(),
      topic: topic.trim(),
      message: message.trim(),
      postedAt: existing?.postedAt ?? DateTime.now(),
      createdBy: existing?.createdBy ?? currentUid(),
    ));
  }
}
