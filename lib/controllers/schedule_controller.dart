import '../models/workout_session_model.dart';
import '../repositories/base_repository.dart';
import '../services/notification_service.dart';
import '../utils/formatters.dart';
import 'crud_controller.dart';

class ScheduleController extends CrudController<WorkoutSessionModel> {
  ScheduleController(super.repository, super.notifications, super.currentUid);

  /// Weekly order: Monday first, then by start time.
  @override
  List<WorkoutSessionModel> sorted(List<WorkoutSessionModel> list) {
    return [...list]..sort((a, b) {
        final byDay = a.dayIndex.compareTo(b.dayIndex);
        return byDay != 0 ? byDay : a.startTime.compareTo(b.startTime);
      });
  }

  @override
  String ownerOf(WorkoutSessionModel record) => record.createdBy;

  @override
  PushMessage? describe(RecordChange<WorkoutSessionModel> change) {
    final c = change.record;
    final when = '${c.day} ${prettyTime(c.startTime)} - ${prettyTime(c.endTime)}';
    switch (change.kind) {
      case ChangeKind.added:
        return PushMessage(
            title: 'New workout session: ${c.workout}', body: '$when · ${c.location}', type: 'schedule');
      case ChangeKind.modified:
        return PushMessage(
            title: 'Workout time changed: ${c.workout}',
            body: 'Now $when · ${c.location}',
            type: 'schedule');
      case ChangeKind.removed:
        return PushMessage(
            title: 'Session cancelled: ${c.workout}', body: when, type: 'schedule');
    }
  }

  /// Null when the times are fine, otherwise the reason they are not.
  String? validateTimes(String start, String end) {
    if (end.compareTo(start) <= 0) return 'End time must be after start time';
    return null;
  }

  Future<bool> submit({
    WorkoutSessionModel? existing,
    required String workout,
    required String trainer,
    required String location,
    required String day,
    required String startTime,
    required String endTime,
  }) {
    return save(WorkoutSessionModel(
      id: existing?.id,
      workout: workout.trim(),
      trainer: trainer.trim(),
      location: location.trim(),
      day: day,
      startTime: startTime,
      endTime: endTime,
      createdBy: existing?.createdBy ?? currentUid(),
    ));
  }
}
