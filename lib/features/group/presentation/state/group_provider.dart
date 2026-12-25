import 'package:flutter/material.dart';

import '../../../../core/models/models.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../services/notification_service.dart';
import '../../data/datasources/group_remote_data_source.dart';
import '../../data/models/create_group_request_model.dart';
import '../../data/models/update_group_request_model.dart';
import '../../data/models/join_group_request_model.dart';
import '../../data/repositories/group_repository_impl.dart';
import '../../domain/repositories/group_repository.dart';
import '../../domain/usecases/create_group_usecase.dart';
import '../../domain/usecases/get_group_by_id_usecase.dart';
import '../../domain/usecases/get_group_messages_usecase.dart';
import '../../domain/usecases/get_groups_usecase.dart';
import '../../domain/usecases/get_my_groups_usecase.dart';
import '../../domain/usecases/join_group_usecase.dart';
import '../../domain/usecases/leave_group_usecase.dart';
import '../../domain/usecases/post_demand_from_group_usecase.dart';
import '../../domain/usecases/send_group_message_usecase.dart';
import '../../domain/usecases/update_group_usecase.dart';
import '../../domain/usecases/delete_group_usecase.dart';

class GroupProvider extends ChangeNotifier {
  final GroupRepository _groupRepository;
  final CreateGroupUseCase _createGroupUseCase;
  final GetMyGroupsUseCase _getMyGroupsUseCase;
  final GetGroupsUseCase _getGroupsUseCase;
  final GetGroupByIdUseCase _getGroupByIdUseCase;
  final JoinGroupUseCase _joinGroupUseCase;
  final LeaveGroupUseCase _leaveGroupUseCase;
  final GetGroupMessagesUseCase _getGroupMessagesUseCase;
  final SendGroupMessageUseCase _sendGroupMessageUseCase;
  final PostDemandFromGroupUseCase _postDemandFromGroupUseCase;
  final UpdateGroupUseCase _updateGroupUseCase;
  final DeleteGroupUseCase _deleteGroupUseCase;
  final UploadService _uploadService;

  /// Default cURL bearer token for group operations
  static const String defaultGroupCurlToken =
      GroupRemoteDataSourceImpl.defaultFallbackToken;

  List<BuyingGroup> _groups = [];
  List<BuyingGroup> _myGroups = [];
  BuyingGroup? _currentGroupDetails;
  final Map<String, List<GroupMessage>> _groupMessages = {};

  bool _isCreatingGroup = false;
  String? _createGroupError;

  bool _isLoadingMyGroups = false;
  String? _myGroupsError;

  bool _isLoadingGroups = false;
  String? _groupsError;

  bool _isLoadingGroupDetails = false;
  String? _groupDetailsError;

  bool _isJoiningGroup = false;
  String? _joinGroupError;

  bool _isLeavingGroup = false;
  String? _leaveGroupError;

  bool _isLoadingMessages = false;
  String? _messagesError;

  bool _isSendingMessage = false;
  String? _sendMessageError;

  bool _isConvertingToDemand = false;
  String? _convertDemandError;
  Map<String, dynamic>? _lastConvertedDemandData;

  bool _isUpdatingGroup = false;
  String? _updateGroupError;

  bool _isDeletingGroup = false;
  String? _deleteGroupError;

  GroupProvider({
    GroupRepository? groupRepository,
    CreateGroupUseCase? createGroupUseCase,
    GetMyGroupsUseCase? getMyGroupsUseCase,
    GetGroupsUseCase? getGroupsUseCase,
    GetGroupByIdUseCase? getGroupByIdUseCase,
    JoinGroupUseCase? joinGroupUseCase,
    LeaveGroupUseCase? leaveGroupUseCase,
    GetGroupMessagesUseCase? getGroupMessagesUseCase,
    SendGroupMessageUseCase? sendGroupMessageUseCase,
    PostDemandFromGroupUseCase? postDemandFromGroupUseCase,
    UpdateGroupUseCase? updateGroupUseCase,
    DeleteGroupUseCase? deleteGroupUseCase,
    UploadService? uploadService,
  })  : _groupRepository = groupRepository ?? GroupRepositoryImpl(),
        _createGroupUseCase = createGroupUseCase ??
            CreateGroupUseCase(groupRepository ?? GroupRepositoryImpl()),
        _getMyGroupsUseCase = getMyGroupsUseCase ??
            GetMyGroupsUseCase(groupRepository ?? GroupRepositoryImpl()),
        _getGroupsUseCase = getGroupsUseCase ??
            GetGroupsUseCase(groupRepository ?? GroupRepositoryImpl()),
        _getGroupByIdUseCase = getGroupByIdUseCase ??
            GetGroupByIdUseCase(groupRepository ?? GroupRepositoryImpl()),
        _joinGroupUseCase = joinGroupUseCase ??
            JoinGroupUseCase(groupRepository ?? GroupRepositoryImpl()),
        _leaveGroupUseCase = leaveGroupUseCase ??
            LeaveGroupUseCase(groupRepository ?? GroupRepositoryImpl()),
        _getGroupMessagesUseCase = getGroupMessagesUseCase ??
            GetGroupMessagesUseCase(groupRepository ?? GroupRepositoryImpl()),
        _sendGroupMessageUseCase = sendGroupMessageUseCase ??
            SendGroupMessageUseCase(groupRepository ?? GroupRepositoryImpl()),
        _postDemandFromGroupUseCase = postDemandFromGroupUseCase ??
            PostDemandFromGroupUseCase(groupRepository ?? GroupRepositoryImpl()),
        _updateGroupUseCase = updateGroupUseCase ??
            UpdateGroupUseCase(groupRepository ?? GroupRepositoryImpl()),
        _deleteGroupUseCase = deleteGroupUseCase ??
            DeleteGroupUseCase(groupRepository ?? GroupRepositoryImpl()),
        _uploadService = uploadService ?? UploadService();

  // Getters
  GroupRepository get groupRepository => _groupRepository;
  List<BuyingGroup> get groups => _groups;
  List<BuyingGroup> get myGroups => _myGroups;
  BuyingGroup? get currentGroupDetails => _currentGroupDetails;

  bool get isCreatingGroup => _isCreatingGroup;
  String? get createGroupError => _createGroupError;

  bool get isLoadingMyGroups => _isLoadingMyGroups;
  String? get myGroupsError => _myGroupsError;

  bool get isLoadingGroups => _isLoadingGroups;
  String? get groupsError => _groupsError;

  bool get isLoadingGroupDetails => _isLoadingGroupDetails;
  String? get groupDetailsError => _groupDetailsError;

  bool get isJoiningGroup => _isJoiningGroup;
  String? get joinGroupError => _joinGroupError;

  bool get isLeavingGroup => _isLeavingGroup;
  bool get isUpdatingGroup => _isUpdatingGroup;
  String? get updateGroupError => _updateGroupError;
  bool get isDeletingGroup => _isDeletingGroup;
  String? get deleteGroupError => _deleteGroupError;
  String? get leaveGroupError => _leaveGroupError;

  bool get isLoadingMessages => _isLoadingMessages;
  String? get messagesError => _messagesError;

  bool get isSendingMessage => _isSendingMessage;
  String? get sendMessageError => _sendMessageError;

  bool get isConvertingToDemand => _isConvertingToDemand;
  String? get convertDemandError => _convertDemandError;
  Map<String, dynamic>? get lastConvertedDemandData => _lastConvertedDemandData;

  List<GroupMessage> getMessagesForGroup(String groupId) {
    if (_groupMessages.containsKey(groupId)) {
      return _groupMessages[groupId]!;
    }
    return getGroupById(groupId)?.messages ?? [];
  }

  void setGroups(List<BuyingGroup> groups) {
    _groups = groups;
    notifyListeners();
  }

  BuyingGroup? getGroupById(String id) {
    if (_currentGroupDetails != null && _currentGroupDetails!.id == id) {
      return _currentGroupDetails;
    }
    try {
      return _groups.firstWhere((g) => g.id == id);
    } catch (_) {
      try {
        return _myGroups.firstWhere((g) => g.id == id);
      } catch (_) {
        return null;
      }
    }
  }

  List<BuyingGroup> getMyGroups(String? currentUserId) {
    if (_myGroups.isNotEmpty) {
      return _myGroups;
    }
    if (currentUserId == null || currentUserId.isEmpty) return [];
    return _groups.where((g) {
      final isCreator = g.createdBy == currentUserId;
      final isMember = g.members.any((m) => m.userId == currentUserId);
      return isCreator || isMember;
    }).toList();
  }

  /// Uploads group image files via POST /api/v1/upload and returns server URLs.
  Future<List<String>> uploadImages({
    required List<UploadFileItem> files,
    String? token,
  }) async {
    return await _uploadService.uploadFiles(
      items: files,
      token: token,
    );
  }

  /// Creates a group using POST /api/v1/groups and immediately fetches user's groups via GET /api/v1/groups/my
  Future<BuyingGroup> createGroup(
    CreateGroupRequestModel request, {
    String? token,
  }) async {
    _isCreatingGroup = true;
    _createGroupError = null;
    notifyListeners();

    try {
      final newGroup = await _createGroupUseCase(
        request,
        token: token ?? defaultGroupCurlToken,
      );

      // Add to local state immediately
      _myGroups = [
        newGroup,
        ..._myGroups.where((g) => g.id != newGroup.id),
      ];
      _groups = [
        newGroup,
        ..._groups.where((g) => g.id != newGroup.id),
      ];
      notifyListeners();

      // Immediately fetch user's groups via GET /api/v1/groups/my as requested
      try {
        await fetchMyGroups(token: token ?? defaultGroupCurlToken);
      } catch (e) {
        debugPrint('⚠️ [GROUP_PROVIDER] fetchMyGroups after create warning: $e');
      }

      return newGroup;
    } catch (e) {
      _createGroupError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    } finally {
      _isCreatingGroup = false;
      notifyListeners();
    }
  }

  /// Fetches my groups using GET /api/v1/groups/my
  Future<List<BuyingGroup>> fetchMyGroups({String? token}) async {
    _isLoadingMyGroups = true;
    _myGroupsError = null;
    notifyListeners();

    try {
      final list = await _getMyGroupsUseCase(
        token: token ?? defaultGroupCurlToken,
      );
      _myGroups = list;

      // Merge into _groups so any reference to getGroupById finds them
      for (final mg in list) {
        final idx = _groups.indexWhere((g) => g.id == mg.id);
        if (idx >= 0) {
          _groups[idx] = mg;
        } else {
          _groups.add(mg);
        }
        NotificationService()
            .subscribeToTopic(topic: 'group_${mg.id}', authToken: token)
            .ignore();
      }
      return _myGroups;
    } catch (e) {
      _myGroupsError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('⚠️ [GROUP_PROVIDER] fetchMyGroups error: $e');
      return _myGroups;
    } finally {
      _isLoadingMyGroups = false;
      notifyListeners();
    }
  }

  /// Fetches open buying groups using GET /api/v1/groups
  Future<List<BuyingGroup>> fetchGroups({
    String? category,
    String? status,
    String? token,
  }) async {
    _isLoadingGroups = true;
    _groupsError = null;
    notifyListeners();

    try {
      final list = await _getGroupsUseCase(
        category: category,
        status: status,
        token: token ?? defaultGroupCurlToken,
      );
      _groups = list;
      return _groups;
    } catch (e) {
      _groupsError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('⚠️ [GROUP_PROVIDER] fetchGroups error: $e');
      return _groups;
    } finally {
      _isLoadingGroups = false;
      notifyListeners();
    }
  }

  /// Fetches group details using GET /api/v1/groups/:id
  Future<BuyingGroup> fetchGroupDetails(
    String groupId, {
    String? token,
  }) async {
    _isLoadingGroupDetails = true;
    _groupDetailsError = null;
    notifyListeners();

    try {
      final group = await _getGroupByIdUseCase(
        groupId,
        token: token ?? defaultGroupCurlToken,
      );
      _currentGroupDetails = group;

      // Update in _groups
      final groupIdx = _groups.indexWhere((g) => g.id == groupId);
      if (groupIdx >= 0) {
        _groups[groupIdx] = group;
      } else {
        _groups.add(group);
      }

      // Update in _myGroups if present
      final myGroupIdx = _myGroups.indexWhere((g) => g.id == groupId);
      if (myGroupIdx >= 0) {
        _myGroups[myGroupIdx] = group;
      }

      return group;
    } catch (e) {
      _groupDetailsError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _isLoadingGroupDetails = false;
      notifyListeners();
    }
  }

  /// Joins a group using POST /api/v1/groups/:id/join
  Future<BuyingGroup> joinGroup(
    String groupId,
    JoinGroupRequestModel request, {
    String? token,
  }) async {
    _isJoiningGroup = true;
    _joinGroupError = null;
    notifyListeners();

    try {
      final updatedGroup = await _joinGroupUseCase(
        groupId: groupId,
        request: request,
        token: token ?? defaultGroupCurlToken,
      );

      _currentGroupDetails = updatedGroup;

      final gIdx = _groups.indexWhere((g) => g.id == groupId);
      if (gIdx >= 0) {
        _groups[gIdx] = updatedGroup;
      } else {
        _groups.add(updatedGroup);
      }

      final mgIdx = _myGroups.indexWhere((g) => g.id == groupId);
      if (mgIdx >= 0) {
        _myGroups[mgIdx] = updatedGroup;
      } else {
        _myGroups.add(updatedGroup);
      }

      // Refresh my groups list
      try {
        await fetchMyGroups(token: token ?? defaultGroupCurlToken);
      } catch (_) {}

      NotificationService()
          .subscribeToTopic(topic: 'group_$groupId', authToken: token)
          .ignore();

      if (updatedGroup.createdBy.isNotEmpty) {
        NotificationService()
            .sendPushNotification(
              title: 'New Group Member 👥',
              body:
                  'A buyer joined "${updatedGroup.name}" (${request.quantity.toInt()} KG).',
              userId: updatedGroup.createdBy,
              data: {'type': 'group', 'groupId': groupId},
              authToken: token,
            )
            .ignore();
      }

      return updatedGroup;
    } catch (e) {
      _joinGroupError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _isJoiningGroup = false;
      notifyListeners();
    }
  }

  /// Leaves a group using DELETE /api/v1/groups/:id/leave
  Future<bool> leaveGroup(
    String groupId, {
    String? token,
  }) async {
    _isLeavingGroup = true;
    _leaveGroupError = null;
    notifyListeners();

    try {
      final resolvedToken =
          token ?? GroupRemoteDataSourceImpl.defaultUpdateDeleteGroupToken;
      final success = await _leaveGroupUseCase(
        groupId,
        token: resolvedToken,
      );

      _myGroups.removeWhere((g) => g.id == groupId);

      NotificationService()
          .unsubscribeFromTopic(topic: 'group_$groupId', authToken: token)
          .ignore();

      // Refresh details to get latest membership status
      try {
        await fetchGroupDetails(groupId, token: resolvedToken);
      } catch (_) {}

      try {
        await fetchMyGroups(token: resolvedToken);
      } catch (_) {}

      return success;
    } catch (e) {
      _leaveGroupError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _isLeavingGroup = false;
      notifyListeners();
    }
  }

  /// Fetches group chat messages using GET /api/v1/groups/:id/messages?page=1&limit=50
  Future<List<GroupMessage>> fetchGroupMessages(
    String groupId, {
    int page = 1,
    int limit = 50,
    String? token,
  }) async {
    _isLoadingMessages = true;
    _messagesError = null;
    notifyListeners();

    try {
      final msgs = await _getGroupMessagesUseCase(
        groupId: groupId,
        page: page,
        limit: limit,
        token: token ?? defaultGroupCurlToken,
      );

      _groupMessages[groupId] = msgs;

      // Update in BuyingGroup
      final grp = getGroupById(groupId);
      if (grp != null) {
        final updatedGrp = grp.copyWith(messages: msgs);
        final gIdx = _groups.indexWhere((g) => g.id == groupId);
        if (gIdx >= 0) _groups[gIdx] = updatedGrp;
        final mgIdx = _myGroups.indexWhere((g) => g.id == groupId);
        if (mgIdx >= 0) _myGroups[mgIdx] = updatedGrp;
        if (_currentGroupDetails?.id == groupId) _currentGroupDetails = updatedGrp;
      }

      return msgs;
    } catch (e) {
      _messagesError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('⚠️ [GROUP_PROVIDER] fetchGroupMessages error: $e');
      return _groupMessages[groupId] ?? [];
    } finally {
      _isLoadingMessages = false;
      notifyListeners();
    }
  }

  /// Sends a group chat message using POST /api/v1/groups/:id/messages
  Future<GroupMessage> sendGroupMessage(
    String groupId,
    String message, {
    String? token,
  }) async {
    _isSendingMessage = true;
    _sendMessageError = null;
    notifyListeners();

    try {
      final newMsg = await _sendGroupMessageUseCase(
        groupId: groupId,
        message: message,
        token: token ?? defaultGroupCurlToken,
      );

      // Append locally
      final currentList = _groupMessages[groupId] ?? getGroupById(groupId)?.messages ?? [];
      _groupMessages[groupId] = [...currentList, newMsg];

      // Update in BuyingGroup
      final grp = getGroupById(groupId);
      if (grp != null) {
        final updatedGrp = grp.copyWith(messages: _groupMessages[groupId]!);
        final gIdx = _groups.indexWhere((g) => g.id == groupId);
        if (gIdx >= 0) _groups[gIdx] = updatedGrp;
        final mgIdx = _myGroups.indexWhere((g) => g.id == groupId);
        if (mgIdx >= 0) _myGroups[mgIdx] = updatedGrp;
        if (_currentGroupDetails?.id == groupId) _currentGroupDetails = updatedGrp;
      }
      notifyListeners();

      // Silently refresh to ensure server timestamp and sender details sync
      try {
        await fetchGroupMessages(groupId, page: 1, limit: 50, token: token ?? defaultGroupCurlToken);
      } catch (_) {}

      final senderLabel =
          newMsg.senderName.isNotEmpty ? '${newMsg.senderName}: ' : '';
      NotificationService()
          .sendPushNotification(
            title: 'New message in ${grp?.name ?? 'Buying Group'} 💬',
            body: '$senderLabel$message',
            topic: 'group_$groupId',
            data: {
              'type': 'group',
              'groupId': groupId,
              'messageId': newMsg.id,
            },
            authToken: token,
          )
          .ignore();

      return newMsg;
    } catch (e) {
      _sendMessageError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _isSendingMessage = false;
      notifyListeners();
    }
  }

  /// Converts the buying group into a market Demand Post
  /// using POST /api/v1/groups/:id/post-demand
  Future<Map<String, dynamic>> convertGroupToDemand(
    String groupId, {
    String? token,
  }) async {
    _isConvertingToDemand = true;
    _convertDemandError = null;
    notifyListeners();

    try {
      final result = await _postDemandFromGroupUseCase(
        groupId: groupId,
        token: token ?? defaultGroupCurlToken,
      );
      _lastConvertedDemandData = result;

      // Extract generated demand ID if available
      final linkedDemandId = result['demandId']?.toString() ??
          result['demand_id']?.toString() ??
          result['data']?['id']?.toString() ??
          result['data']?['demandId']?.toString() ??
          result['data']?['demand_id']?.toString() ??
          result['id']?.toString();

      // Locally update the group status and linked demand id
      final grp = getGroupById(groupId);
      if (grp != null) {
        final updatedGrp = grp.copyWith(
          status: GroupBuyStatus.active,
          linkedDemandId: linkedDemandId ?? grp.linkedDemandId,
        );
        final gIdx = _groups.indexWhere((g) => g.id == groupId);
        if (gIdx >= 0) _groups[gIdx] = updatedGrp;
        final mgIdx = _myGroups.indexWhere((g) => g.id == groupId);
        if (mgIdx >= 0) _myGroups[mgIdx] = updatedGrp;
        if (_currentGroupDetails?.id == groupId) _currentGroupDetails = updatedGrp;
      }
      notifyListeners();

      // Refresh group details from server
      try {
        await fetchGroupDetails(groupId, token: token ?? defaultGroupCurlToken);
      } catch (_) {}

      // Refresh my groups list as well
      try {
        await fetchMyGroups(token: token ?? defaultGroupCurlToken);
      } catch (_) {}

      final groupName = grp?.name ?? 'Buying Group';
      NotificationService()
          .sendPushNotification(
            title: 'Group Converted to Demand 📦',
            body:
                '"$groupName" has been posted to the market as a Demand!',
            topic: 'group_$groupId',
            data: {
              'type': 'demand',
              'groupId': groupId,
              if (linkedDemandId != null && linkedDemandId.isNotEmpty)
                'demandId': linkedDemandId,
            },
            authToken: token,
          )
          .ignore();

      return result;
    } catch (e) {
      _convertDemandError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _isConvertingToDemand = false;
      notifyListeners();
    }
  }

  /// Updates a buying group using PATCH /api/v1/groups/{groupId}
  Future<BuyingGroup> updateGroup({
    required String groupId,
    required UpdateGroupRequestModel request,
    String? token,
  }) async {
    _isUpdatingGroup = true;
    _updateGroupError = null;
    notifyListeners();

    try {
      final updated = await _updateGroupUseCase(
        groupId: groupId,
        request: request,
        token: token ?? GroupRemoteDataSourceImpl.defaultUpdateDeleteGroupToken,
      );

      final existing = getGroupById(groupId);
      final merged = updated.copyWith(
        members: updated.members.isNotEmpty ? updated.members : existing?.members,
        messages: updated.messages.isNotEmpty ? updated.messages : existing?.messages,
        filledQuantity: updated.filledQuantity > 0
            ? updated.filledQuantity
            : existing?.filledQuantity,
        groupImage: (updated.groupImage != null &&
                updated.groupImage!.trim().isNotEmpty)
            ? updated.groupImage
            : (request.groupImage != null &&
                    request.groupImage!.trim().isNotEmpty
                ? request.groupImage
                : existing?.groupImage),
      );

      final gIdx = _groups.indexWhere((g) => g.id == groupId);
      if (gIdx >= 0) _groups[gIdx] = merged;
      final mgIdx = _myGroups.indexWhere((g) => g.id == groupId);
      if (mgIdx >= 0) _myGroups[mgIdx] = merged;
      if (_currentGroupDetails?.id == groupId) {
        _currentGroupDetails = merged;
      }

      notifyListeners();
      return merged;
    } catch (e) {
      _updateGroupError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _isUpdatingGroup = false;
      notifyListeners();
    }
  }

  /// Deletes a buying group using DELETE /api/v1/groups/{groupId}
  Future<bool> deleteGroup({
    required String groupId,
    String? token,
  }) async {
    _isDeletingGroup = true;
    _deleteGroupError = null;
    notifyListeners();

    try {
      final success = await _deleteGroupUseCase(
        groupId: groupId,
        token: token ?? GroupRemoteDataSourceImpl.defaultUpdateDeleteGroupToken,
      );

      if (success) {
        _groups.removeWhere((g) => g.id == groupId);
        _myGroups.removeWhere((g) => g.id == groupId);

      NotificationService()
          .unsubscribeFromTopic(topic: 'group_$groupId', authToken: token)
          .ignore();
        if (_currentGroupDetails?.id == groupId) {
          _currentGroupDetails = null;
        }
        _groupMessages.remove(groupId);
      }

      notifyListeners();
      return success;
    } catch (e) {
      _deleteGroupError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      _isDeletingGroup = false;
      notifyListeners();
    }
  }
}
