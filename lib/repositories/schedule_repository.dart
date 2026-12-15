import '../models/workout_session_model.dart';
import '../utils/constants.dart';
import 'base_repository.dart';

class ScheduleRepository extends BaseRepository<WorkoutSessionModel> {
  ScheduleRepository(super.service);

  @override
  String get collection => Collections.schedules;

  @override
  WorkoutSessionModel fromMap(String id, Map<String, dynamic> map) =>
      WorkoutSessionModel.fromMap(id, map);
}
