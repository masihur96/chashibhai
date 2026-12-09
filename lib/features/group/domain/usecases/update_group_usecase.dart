import '../../../../core/models/models.dart';
import '../../data/models/update_group_request_model.dart';
import '../../data/repositories/group_repository_impl.dart';
import '../repositories/group_repository.dart';

class UpdateGroupUseCase {
  final GroupRepository repository;

  UpdateGroupUseCase([GroupRepository? repository])
      : repository = repository ?? GroupRepositoryImpl();

  Future<BuyingGroup> call({
    required String groupId,
    required UpdateGroupRequestModel request,
    String? token,
  }) {
    return repository.updateGroup(
      groupId: groupId,
      request: request,
      token: token,
    );
  }
}
