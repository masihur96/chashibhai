class LoginRequestModel {
  final String phone;
  final String password;

  const LoginRequestModel({
    required this.phone,
    required this.password,
  });

  Map<String, dynamic> toJson() {
    return {
      'phone': phone,
      'password': password,
    };
  }
}

class LoginOrRegisterRequestModel {
  final String phone;
  final String password;
  final String? name;
  final String? role;

  const LoginOrRegisterRequestModel({
    required this.phone,
    required this.password,
    this.name,
    this.role,
  });

  Map<String, dynamic> toJson() {
    return {
      'phone': phone.trim(),
      'password': password,
      if (name != null && name!.trim().isNotEmpty) 'name': name!.trim(),
      if (role != null && role!.trim().isNotEmpty)
        'role': role!.trim().toUpperCase(),
    };
  }
}
