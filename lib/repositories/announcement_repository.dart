import '../models/announcement_model.dart';
import '../utils/constants.dart';
import 'base_repository.dart';

class AnnouncementRepository extends BaseRepository<AnnouncementModel> {
  AnnouncementRepository(super.service);

  @override
  String get collection => Collections.announcements;

  @override
  String? get orderBy => 'postedAt';

  @override
  bool get descending => true; // newest first

  @override
  AnnouncementModel fromMap(String id, Map<String, dynamic> map) =>
      AnnouncementModel.fromMap(id, map);
}
