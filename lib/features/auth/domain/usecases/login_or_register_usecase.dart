import '../entities/auth_flow_result.dart';
import '../repositories/auth_repository.dart';

class LoginOrRegisterUseCase {
  final AuthRepository repository;

  LoginOrRegisterUseCase(this.repository);

  Future<AuthFlowResult> call({
    required String phone,
    required String password,
    String? name,
    String? role,
  }) {
    return repository.loginOrRegister(
      phone: phone,
      password: password,
      name: name,
      role: role,
    );
  }
}
