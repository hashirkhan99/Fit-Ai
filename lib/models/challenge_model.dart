import 'package:cloud_firestore/cloud_firestore.dart';
import 'hub_record.dart';

class ChallengeModel implements HubRecord {
  const ChallengeModel({
    this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.endDate,
    this.createdBy = '',
  });

  @override
  final String? id;
  final String title;
  final String category;
  final String description;
  final DateTime endDate;
  final String createdBy;

  bool get isEnded => endDate.isBefore(DateTime.now());

  factory ChallengeModel.fromMap(String id, Map<String, dynamic> map) {
    return ChallengeModel(
      id: id,
      title: map['title'] as String? ?? '',
      category: map['category'] as String? ?? '',
      description: map['description'] as String? ?? '',
      endDate: (map['endDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: map['createdBy'] as String? ?? '',
    );
  }

  @override
  Map<String, dynamic> toMap() => {
        'title': title,
        'category': category,
        'description': description,
        'endDate': Timestamp.fromDate(endDate),
        'createdBy': createdBy,
      };
}
