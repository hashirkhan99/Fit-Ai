import 'package:cloud_firestore/cloud_firestore.dart';
import 'hub_record.dart';

class AnnouncementModel implements HubRecord {
  const AnnouncementModel({
    this.id,
    required this.title,
    required this.topic,
    required this.message,
    required this.postedAt,
    this.createdBy = '',
  });

  @override
  final String? id;
  final String title;
  final String topic;
  final String message;
  final DateTime postedAt;
  final String createdBy;

  factory AnnouncementModel.fromMap(String id, Map<String, dynamic> map) {
    return AnnouncementModel(
      id: id,
      title: map['title'] as String? ?? '',
      topic: map['topic'] as String? ?? '',
      message: map['message'] as String? ?? '',
      postedAt: (map['postedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: map['createdBy'] as String? ?? '',
    );
  }

  @override
  Map<String, dynamic> toMap() => {
        'title': title,
        'topic': topic,
        'message': message,
        'postedAt': Timestamp.fromDate(postedAt),
        'createdBy': createdBy,
      };
}
