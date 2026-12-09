import '../../data/repositories/group_repository_impl.dart';
import '../repositories/group_repository.dart';

class DeleteGroupUseCase {
  final GroupRepository repository;

  DeleteGroupUseCase([GroupRepository? repository])
      : repository = repository ?? GroupRepositoryImpl();

  Future<bool> call({
    required String groupId,
    String? token,
  }) {
    return repository.deleteGroup(
      groupId: groupId,
      token: token,
    );
  }
}
