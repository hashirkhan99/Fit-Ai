import '../utils/constants.dart';
import 'hub_record.dart';

class WorkoutSessionModel implements HubRecord {
  const WorkoutSessionModel({
    this.id,
    required this.workout,
    required this.trainer,
    required this.location,
    required this.day,
    required this.startTime,
    required this.endTime,
    this.createdBy = '',
  });

  @override
  final String? id;
  final String workout;
  final String trainer;
  final String location;
  final String day; // one of kWeekDays
  final String startTime; // "HH:mm"
  final String endTime; // "HH:mm"
  final String createdBy;

  /// Monday = 0 ... Sunday = 6, used to sort the week.
  int get dayIndex {
    final i = kWeekDays.indexOf(day);
    return i < 0 ? kWeekDays.length : i;
  }

  factory WorkoutSessionModel.fromMap(String id, Map<String, dynamic> map) {
    return WorkoutSessionModel(
      id: id,
      workout: map['workout'] as String? ?? '',
      trainer: map['trainer'] as String? ?? '',
      location: map['location'] as String? ?? '',
      day: map['day'] as String? ?? kWeekDays.first,
      startTime: map['startTime'] as String? ?? '08:30',
      endTime: map['endTime'] as String? ?? '10:00',
      createdBy: map['createdBy'] as String? ?? '',
    );
  }

  @override
  Map<String, dynamic> toMap() => {
        'workout': workout,
        'trainer': trainer,
        'location': location,
        'day': day,
        'startTime': startTime,
        'endTime': endTime,
        'createdBy': createdBy,
      };
}
