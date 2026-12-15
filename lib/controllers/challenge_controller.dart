import '../models/challenge_model.dart';
import '../repositories/base_repository.dart';
import '../services/notification_service.dart';
import '../utils/formatters.dart';
import 'crud_controller.dart';

class ChallengeController extends CrudController<ChallengeModel> {
  ChallengeController(super.repository, super.notifications, super.currentUid);

  int get activeCount => items.where((a) => !a.isEnded).length;

  @override
  String ownerOf(ChallengeModel record) => record.createdBy;

  @override
  PushMessage? describe(RecordChange<ChallengeModel> change) {
    final a = change.record;
    switch (change.kind) {
      case ChangeKind.added:
        return PushMessage(
          title: 'New challenge: ${a.title}',
          body: '${a.category} · ends ${formatDate(a.endDate)}',
          type: 'challenge',
        );
      case ChangeKind.modified:
        return PushMessage(
          title: 'Challenge updated: ${a.title}',
          body: '${a.category} · ends ${formatDate(a.endDate)}',
          type: 'challenge',
        );
      case ChangeKind.removed:
        return null;
    }
  }

  Future<bool> submit({
    ChallengeModel? existing,
    required String title,
    required String category,
    required String description,
    required DateTime endDate,
  }) {
    return save(ChallengeModel(
      id: existing?.id,
      title: title.trim(),
      category: category.trim(),
      description: description.trim(),
      endDate: endDate,
      createdBy: existing?.createdBy ?? currentUid(),
    ));
  }
}
