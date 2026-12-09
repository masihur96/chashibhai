import '../../../../core/models/models.dart';
import '../../domain/repositories/group_repository.dart';
import '../datasources/group_remote_data_source.dart';
import '../models/create_group_request_model.dart';
import '../models/update_group_request_model.dart';
import '../models/join_group_request_model.dart';

class GroupRepositoryImpl implements GroupRepository {
  final GroupRemoteDataSource _remoteDataSource;

  GroupRepositoryImpl({GroupRemoteDataSource? remoteDataSource})
      : _remoteDataSource = remoteDataSource ?? GroupRemoteDataSourceImpl();

  @override
  Future<BuyingGroup> createGroup({
    required CreateGroupRequestModel request,
    String? token,
  }) {
    return _remoteDataSource.createGroup(request: request, token: token);
  }

  @override
  Future<List<BuyingGroup>> getMyGroups({String? token}) {
    return _remoteDataSource.getMyGroups(token: token);
  }

  @override
  Future<List<BuyingGroup>> getGroups({
    String? category,
    String? status,
    String? token,
  }) {
    return _remoteDataSource.getGroups(
      category: category,
      status: status,
      token: token,
    );
  }

  @override
  Future<BuyingGroup> getGroupById({
    required String groupId,
    String? token,
  }) {
    return _remoteDataSource.getGroupById(groupId: groupId, token: token);
  }

  @override
  Future<BuyingGroup> joinGroup({
    required String groupId,
    required JoinGroupRequestModel request,
    String? token,
  }) {
    return _remoteDataSource.joinGroup(
      groupId: groupId,
      request: request,
      token: token,
    );
  }

  @override
  Future<bool> leaveGroup({
    required String groupId,
    String? token,
  }) {
    return _remoteDataSource.leaveGroup(groupId: groupId, token: token);
  }

  @override
  Future<List<GroupMessage>> getGroupMessages({
    required String groupId,
    int page = 1,
    int limit = 50,
    String? token,
  }) {
    return _remoteDataSource.getGroupMessages(
      groupId: groupId,
      page: page,
      limit: limit,
      token: token,
    );
  }

  @override
  Future<GroupMessage> sendGroupMessage({
    required String groupId,
    required String message,
    String? token,
  }) {
    return _remoteDataSource.sendGroupMessage(
      groupId: groupId,
      message: message,
      token: token,
    );
  }

  @override
  Future<Map<String, dynamic>> postDemandFromGroup({
    required String groupId,
    String? token,
  }) {
    return _remoteDataSource.postDemandFromGroup(
      groupId: groupId,
      token: token,
    );
  }

  @override
  Future<BuyingGroup> updateGroup({
    required String groupId,
    required UpdateGroupRequestModel request,
    String? token,
  }) {
    return _remoteDataSource.updateGroup(
      groupId: groupId,
      request: request,
      token: token,
    );
  }

  @override
  Future<bool> deleteGroup({
    required String groupId,
    String? token,
  }) {
    return _remoteDataSource.deleteGroup(
      groupId: groupId,
      token: token,
    );
  }
}
