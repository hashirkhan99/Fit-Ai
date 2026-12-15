import '../models/challenge_model.dart';
import '../utils/constants.dart';
import 'base_repository.dart';

class ChallengeRepository extends BaseRepository<ChallengeModel> {
  ChallengeRepository(super.service);

  @override
  String get collection => Collections.challenges;

  @override
  String? get orderBy => 'endDate';

  @override
  ChallengeModel fromMap(String id, Map<String, dynamic> map) =>
      ChallengeModel.fromMap(id, map);
}
