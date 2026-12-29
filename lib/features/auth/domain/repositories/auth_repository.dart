import '../../../../core/services/upload_service.dart';
import '../../data/models/token_model.dart';
import '../entities/auth_flow_result.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<bool> checkPhoneRegistered(String phone);
  Future<AuthFlowResult> loginOrRegister({
    required String phone,
    required String password,
    String? name,
    String? role,
  });
  Future<UserEntity> register({
    required String name,
    required String phone,
    required String password,
    required String role,
  });
  Future<UserEntity> login({
    required String phone,
    required String password,
  });
  Future<UserEntity> getMe(String token);
  Future<TokenModel> refreshToken(String refreshToken);
  Future<UserEntity?> getProfile(String userId);
  Future<bool> changePassword(String oldPassword, String newPassword);
  Future<void> logout([String? token]);
  Future<UserEntity> updateProfile({
    required String token,
    required Map<String, dynamic> data,
  });
  Future<UserEntity> submitKyc({
    required String token,
    required String nidNumber,
    required UploadFileItem nidFront,
    required UploadFileItem nidBack,
  });
}
