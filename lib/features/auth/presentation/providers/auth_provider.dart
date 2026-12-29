import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../../../../core/models/models.dart';
import '../../../../core/services/token_refresh_service.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../services/notification_service.dart';
import '../../data/datasources/auth_remote_data_source.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/auth_flow_result.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/get_me_usecase.dart';
import '../../domain/usecases/login_or_register_usecase.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/logout_usecase.dart';
import '../../domain/usecases/refresh_token_usecase.dart';
import '../../domain/usecases/register_usecase.dart';
import '../../domain/usecases/update_profile_usecase.dart';

class AuthProvider extends ChangeNotifier {
  AppUser? _currentUser;
  UserRole _browseRole = UserRole.buyer;
  bool _biometricEnabled = false;
  final LocalAuthentication _localAuth = LocalAuthentication();

  // Loading, token and error state
  bool _isLoading = false;
  String? _errorMessage;
  String? _token; // Access Token
  String? _refreshToken; // Refresh Token
  UserEntity? _registeredUser;

  final StorageService _storageService;
  final LoginOrRegisterUseCase _loginOrRegisterUseCase;
  final RegisterUseCase _registerUseCase;
  final LoginUseCase _loginUseCase;
  final GetMeUseCase _getMeUseCase;
  final RefreshTokenUseCase _refreshTokenUseCase;
  final LogoutUseCase _logoutUseCase;
  final UpdateProfileUseCase _updateProfileUseCase;

  final AuthRepository? _authRepository;

  AuthProvider({
    StorageService? storageService,
    AuthRepository? authRepository,
    LoginOrRegisterUseCase? loginOrRegisterUseCase,
    RegisterUseCase? registerUseCase,
    LoginUseCase? loginUseCase,
    GetMeUseCase? getMeUseCase,
    RefreshTokenUseCase? refreshTokenUseCase,
    LogoutUseCase? logoutUseCase,
    UpdateProfileUseCase? updateProfileUseCase,
  }) : _storageService = storageService ?? StorageService(),
       _authRepository = authRepository ?? AuthRepositoryImpl(),
       _loginOrRegisterUseCase =
           loginOrRegisterUseCase ??
           LoginOrRegisterUseCase(AuthRepositoryImpl()),
       _registerUseCase =
           registerUseCase ?? RegisterUseCase(AuthRepositoryImpl()),
       _loginUseCase = loginUseCase ?? LoginUseCase(AuthRepositoryImpl()),
       _getMeUseCase = getMeUseCase ?? GetMeUseCase(AuthRepositoryImpl()),
       _refreshTokenUseCase =
           refreshTokenUseCase ?? RefreshTokenUseCase(AuthRepositoryImpl()),
       _logoutUseCase =
           logoutUseCase ?? LogoutUseCase(AuthRepositoryImpl()),
       _updateProfileUseCase =
           updateProfileUseCase ?? UpdateProfileUseCase(AuthRepositoryImpl()) {
    TokenRefreshManager().addTokenListener((newAccessToken, newRefreshToken) {
      _token = newAccessToken;
      if (newRefreshToken != null && newRefreshToken.isNotEmpty) {
        _refreshToken = newRefreshToken;
      }
      notifyListeners();
    });
  }

  // Getters
  AppUser? get currentUser => _currentUser;
  UserRole get userRole => _currentUser?.role ?? UserRole.buyer;
  UserRole get browseRole => _browseRole;
  bool get isAuthenticated => _currentUser != null;
  double get walletBalance => _currentUser?.walletBalance ?? 0.0;
  bool get biometricEnabled => _biometricEnabled;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get token => _token;
  String? get refreshToken => _refreshToken;
  UserEntity? get registeredUser => _registeredUser;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void setBrowseRole(UserRole role, {bool notify = true}) {
    if (role == UserRole.admin) return;
    if (_browseRole != role) {
      _browseRole = role;
      if (notify) {
        notifyListeners();
      }
    }
  }

  void setCurrentUser(AppUser? user) {
    _currentUser = user;
    if (user != null && user.role != UserRole.admin) {
      _browseRole = user.role;
    }
    notifyListeners();
  }

  void updateWalletBalance(double balance) {
    if (_currentUser == null) return;
    _currentUser = _currentUser!.copyWith(walletBalance: balance);
    notifyListeners();
  }

  void setBiometricEnabled(bool enabled) {
    _biometricEnabled = enabled;
    notifyListeners();
  }

  /// Updates in-memory access and refresh tokens (e.g. after background refresh)
  void updateTokens({required String accessToken, String? refreshToken}) {
    _token = accessToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      _refreshToken = refreshToken;
    }
    notifyListeners();
  }

  /// Helper to convert UserEntity to AppUser
  /// Maps to exact UserRole enum values: UserRole.farmer, UserRole.buyer, UserRole.admin
  AppUser _mapUserEntityToAppUser(UserEntity user) {
    UserRole mappedRole;
    final r = user.role.trim().toLowerCase();
    if (r == 'farmer') {
      mappedRole = UserRole.farmer;
    } else if (r == 'admin' || r == 'super_admin' || r == 'superadmin') {
      mappedRole = UserRole.admin;
    } else {
      mappedRole = UserRole.buyer;
    }

    final userName = user.name.isNotEmpty
        ? user.name
        : (_currentUser?.name.isNotEmpty == true
            ? _currentUser!.name
            : (user.phone.isNotEmpty ? user.phone : 'User'));

    final userPhone = user.phone.isNotEmpty
        ? user.phone
        : (_currentUser?.phone ?? '');

    return AppUser(
      id: user.id ?? 'u_${DateTime.now().millisecondsSinceEpoch}',
      name: userName,
      phone: userPhone,
      role: mappedRole,
      rating: user.rating > 0 ? user.rating : (_currentUser?.rating ?? 0.0),
      walletBalance: user.walletBalance > 0
          ? user.walletBalance
          : (_currentUser?.walletBalance ?? 0.0),
      email: user.email ?? _currentUser?.email,
      avatarUrl: user.avatarUrl ?? _currentUser?.avatarUrl,
      district: user.district ?? _currentUser?.district,
      address: user.address ?? _currentUser?.address,
      latitude: user.latitude ?? _currentUser?.latitude,
      longitude: user.longitude ?? _currentUser?.longitude,
      nidNumber: user.nidNumber ?? _currentUser?.nidNumber,
      nidFrontUrl: user.nidFrontUrl ?? _currentUser?.nidFrontUrl,
      nidBackUrl: user.nidBackUrl ?? _currentUser?.nidBackUrl,
      kycStatus: user.kycStatus ?? _currentUser?.kycStatus,
      isVerified: user.isVerified,
    );
  }

  /// Checks Hive for stored access token, fetches current user by this token via /users/me,
  /// and restores the authenticated session if valid.
  Future<bool> tryAutoLogin() async {
    try {
      final savedToken = await _storageService.getAccessToken();
      if (savedToken != null && savedToken.isNotEmpty) {
        debugPrint('🔍 [HIVE] Found access token in Hive storage. Fetching user via /users/me...');
        _token = savedToken;
        _refreshToken = await _storageService.getRefreshToken();
        final meUser = await fetchCurrentUser(savedToken);
        return meUser != null;
      }
    } catch (e) {
      debugPrint('⚠️ [HIVE] Auto-login error: $e');
    }
    return false;
  }

  /// Generates a new access token using the refresh token stored in Hive via POST /api/v1/auth/refresh
  Future<String?> refreshAccessToken() async {
    final tokenToRefresh =
        _refreshToken ?? await _storageService.getRefreshToken();

    if (tokenToRefresh == null || tokenToRefresh.isEmpty) {
      debugPrint('No refresh token available in Hive to generate new access token.');
      return null;
    }

    try {
      debugPrint('Refreshing access token via POST /api/v1/auth/refresh...');
      final tokenModel = await _refreshTokenUseCase(tokenToRefresh);

      _token = tokenModel.accessToken;
      if (tokenModel.refreshToken != null && tokenModel.refreshToken!.isNotEmpty) {
        _refreshToken = tokenModel.refreshToken;
      }

      // Update tokens in Hive
      await _storageService.saveAuthTokens(
        accessToken: tokenModel.accessToken,
        refreshToken: _refreshToken,
      );

      debugPrint('Access token refreshed and stored in Hive successfully.');
      notifyListeners();
      return _token;
    } catch (e) {
      debugPrint('Error refreshing access token: $e');
      // If refresh token is expired or invalid, clear stored session from Hive
      if (e is TokenExpiredException ||
          e.toString().contains('401') ||
          e.toString().contains('403')) {
        await logout();
      }
      return null;
    }
  }

  /// Fetches current user profile from GET /api/v1/users/me using access token.
  /// If the access token is expired (HTTP 401), automatically generates a new
  /// access token via /auth/refresh and retries the request seamlessly!
  Future<UserEntity?> fetchCurrentUser(String accessToken) async {
    try {
      final meUser = await _getMeUseCase(accessToken);
      _token = accessToken;
      await _storageService.setString('auth_token', accessToken);
      _currentUser = _mapUserEntityToAppUser(meUser);
      if (_currentUser != null && _currentUser!.role != UserRole.admin) {
        _browseRole = _currentUser!.role;
      }
      debugPrint('👤 [AUTH] Authenticated User: ${_currentUser?.name} | Role: ${_currentUser?.role.name.toUpperCase()}');
      notifyListeners();
      _syncNotificationsForCurrentUser(accessToken);
      return meUser;
    } on TokenExpiredException catch (_) {
      debugPrint(
        'Access token expired on /users/me. Attempting token refresh...',
      );
      // Generate new access token using refresh token stored in Hive
      final newAccessToken = await refreshAccessToken();
      if (newAccessToken != null && newAccessToken.isNotEmpty) {
        try {
          debugPrint('Retrying /users/me with newly generated access token...');
          final retriedUser = await _getMeUseCase(newAccessToken);
          _currentUser = _mapUserEntityToAppUser(retriedUser);
          if (_currentUser != null && _currentUser!.role != UserRole.admin) {
            _browseRole = _currentUser!.role;
          }
          notifyListeners();
          _syncNotificationsForCurrentUser(newAccessToken);
          return retriedUser;
        } catch (retryError) {
          debugPrint('Failed /users/me after token refresh: $retryError');
          return null;
        }
      }
      return null;
    } catch (e) {
      // Check if general exception message indicates unauthorized / 401
      if (e.toString().contains('401') ||
          e.toString().toLowerCase().contains('unauthorized')) {
        debugPrint('401 detected on /users/me. Attempting token refresh...');
        final newAccessToken = await refreshAccessToken();
        if (newAccessToken != null && newAccessToken.isNotEmpty) {
          try {
            final retriedUser = await _getMeUseCase(newAccessToken);
            _currentUser = _mapUserEntityToAppUser(retriedUser);
            if (_currentUser != null && _currentUser!.role != UserRole.admin) {
              _browseRole = _currentUser!.role;
            }
            notifyListeners();
            _syncNotificationsForCurrentUser(newAccessToken);
            return retriedUser;
          } catch (_) {
            return null;
          }
        }
      }
      debugPrint('Error fetching /users/me: $e');
      return null;
    }
  }

  void _syncNotificationsForCurrentUser(String? authToken) {
    final user = _currentUser;
    if (user == null) return;
    NotificationService()
        .syncFcmWithBackend(
          userId: user.id,
          role: user.role,
          district: user.district,
          authToken: authToken,
        )
        .ignore();
  }

  Future<void> _completeAuthenticatedSession({
    required String? accessToken,
    required String? refreshToken,
    UserEntity? fallbackUser,
  }) async {
    var syncedViaGetMe = false;
    if (accessToken != null && accessToken.isNotEmpty) {
      _token = accessToken;
      _refreshToken = refreshToken;

      // Save tokens via existing Hive StorageService
      await _storageService.saveAuthTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );

      // Fetch current user via /users/me using the access token
      final meUser = await fetchCurrentUser(accessToken);
      if (meUser != null) {
        syncedViaGetMe = true;
      } else if (fallbackUser != null) {
        _currentUser = _mapUserEntityToAppUser(fallbackUser);
      }
    } else if (fallbackUser != null) {
      _currentUser = _mapUserEntityToAppUser(fallbackUser);
    }

    if (_currentUser != null && _currentUser!.role != UserRole.admin) {
      _browseRole = _currentUser!.role;
    }

    if (!syncedViaGetMe) {
      _syncNotificationsForCurrentUser(_token);
    }
  }

  /// Checks whether [phone] already exists in the backend database.
  ///
  /// Returns `true` if registered (proceed to password login),
  /// `false` if not found (proceed to name + password registration),
  /// or `null` if the request failed (with [errorMessage] populated).
  Future<bool?> checkPhoneRegistered(String phone) async {
    if (_isLoading) return null;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final repo = _authRepository ?? AuthRepositoryImpl();
      final exists = await repo.checkPhoneRegistered(phone);
      _isLoading = false;
      notifyListeners();
      return exists;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Unified login or conditional registration via POST /api/v1/auth/login-or-register.
  ///
  /// - Step 1: Call with [phone] and [password] only.
  ///   - Existing user + valid password -> saves tokens, fetches `/users/me`, returns `LOGIN_SUCCESS`.
  ///   - Existing user + wrong password -> sets `errorMessage` and returns `null`.
  ///   - New user -> returns `REGISTRATION_REQUIRED` without saving tokens or setting errors.
  /// - Step 3: Call with [phone], [password], [name], and [role] (`FARMER` or `BUYER`).
  ///   - Creates account, saves tokens, fetches `/users/me`, returns `REGISTRATION_SUCCESS`.
  Future<AuthFlowResult?> loginOrRegister({
    required String phone,
    required String password,
    String? name,
    String? role,
  }) async {
    if (_isLoading) return null;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _loginOrRegisterUseCase(
        phone: phone,
        password: password,
        name: name,
        role: role,
      );

      if (result.requiresRegistration) {
        _isLoading = false;
        notifyListeners();
        return result;
      }

      if (result.status == AuthFlowStatus.registrationSuccess) {
        _registeredUser = result.user;
      }

      await _completeAuthenticatedSession(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
        fallbackUser: result.user,
      );

      _isLoading = false;
      notifyListeners();
      return result;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Logs in a user with phone and password via API, stores access & refresh tokens in Hive,
  /// then immediately fetches current user via GET /api/v1/users/me with access token.
  Future<bool> login({required String phone, required String password}) async {
    if (_isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final loginUser = await _loginUseCase(phone: phone, password: password);

      await _completeAuthenticatedSession(
        accessToken: loginUser.token,
        refreshToken: loginUser.refreshToken,
        fallbackUser: loginUser,
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Registers a new user with backend API, stores access & refresh tokens into Hive,
  /// then fetches current user via GET /api/v1/users/me with access token.
  Future<bool> register({
    required String name,
    required String phone,
    required String password,
    required String role,
  }) async {
    if (_isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final regUser = await _registerUseCase(
        name: name,
        phone: phone,
        password: password,
        role: role,
      );

      _registeredUser = regUser;

      await _completeAuthenticatedSession(
        accessToken: regUser.token,
        refreshToken: regUser.refreshToken,
        fallbackUser: regUser,
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Logs out user: calls POST /api/v1/auth/logout API with bearer token,
  /// cleans Hive data, clears in-memory state and notifies listeners.
  Future<void> logout() async {
    final tokenToInvalidate = _token ?? await _storageService.getAccessToken();
    final userIdToUnsubscribe = _currentUser?.id;

    if (userIdToUnsubscribe != null && userIdToUnsubscribe.isNotEmpty) {
      await NotificationService().clearFcmOnLogout(
        userId: userIdToUnsubscribe,
        authToken: tokenToInvalidate,
      );
    }

    if (tokenToInvalidate != null && tokenToInvalidate.isNotEmpty) {
      try {
        debugPrint('🚪 [AUTH] Calling POST /api/v1/auth/logout with token: ${tokenToInvalidate.substring(0, tokenToInvalidate.length > 20 ? 20 : tokenToInvalidate.length)}...');
        await _logoutUseCase(tokenToInvalidate);
      } catch (e) {
        debugPrint('⚠️ [AUTH] Logout API call failed: $e');
      }
    }

    _token = null;
    _refreshToken = null;
    _currentUser = null;
    // Clean Hive data
    await _storageService.clearAuthData();
    notifyListeners();
  }

  /// Updates user profile on the server via PATCH /api/v1/users/profile matching curl:
  /// {
  ///   "name": "Rafiq Ahmed",
  ///   "avatarUrl": "https://cdn.example.com/avatar.jpg",
  ///   "avatar_url": "https://cdn.example.com/avatar.jpg",
  ///   "avatar": "https://cdn.example.com/avatar.jpg",
  ///   "district": "Gazipur",
  ///   "address": "Bogra, Basoh Sorok , National Univercity Gazipur",
  ///   "latitude": 24.8465,
  ///   "lat": 24.8465,
  ///   "longitude": 89.3773,
  ///   "lng": 89.3773,
  ///   "long": 89.3773
  /// }
  Future<bool> updateProfile({
    required String name,
    String? avatarUrl,
    String? district,
    String? address,
    double? latitude,
    double? longitude,
    String? file,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    String? activeToken = _token ?? await _storageService.getAccessToken();
    if (activeToken == null || activeToken.isEmpty) {
      _errorMessage = 'User not authenticated.';
      _isLoading = false;
      notifyListeners();
      return false;
    }

    final trimmedName = name.trim();
    final trimmedAvatar = avatarUrl?.trim();
    final trimmedDistrict = district?.trim();
    final trimmedAddress = address?.trim();
    final trimmedFile = file?.trim();

    final payload = <String, dynamic>{
      'name': trimmedName,
      if (trimmedAvatar != null && trimmedAvatar.isNotEmpty) ...{
        'avatarUrl': trimmedAvatar,
        'avatar_url': trimmedAvatar,
        'avatar': trimmedAvatar,
      },
      if (trimmedDistrict != null && trimmedDistrict.isNotEmpty)
        'district': trimmedDistrict,
      if (trimmedAddress != null && trimmedAddress.isNotEmpty)
        'address': trimmedAddress,
      if (latitude != null) ...{
        'latitude': latitude,
        'lat': latitude,
      },
      if (longitude != null) ...{
        'longitude': longitude,
        'lng': longitude,
        'long': longitude,
      },
      if (trimmedFile != null && trimmedFile.isNotEmpty)
        'file': trimmedFile,
    };

    try {
      UserEntity updatedUserEntity;
      try {
        updatedUserEntity = await _updateProfileUseCase(
          token: activeToken,
          data: payload,
        );
      } on TokenExpiredException catch (_) {
        debugPrint(
          '🔄 [AUTH] Token expired on PATCH /users/profile. Refreshing token...',
        );
        final refreshedToken = await refreshAccessToken();
        if (refreshedToken == null || refreshedToken.isEmpty) {
          rethrow;
        }
        activeToken = refreshedToken;
        updatedUserEntity = await _updateProfileUseCase(
          token: activeToken,
          data: payload,
        );
      }

      _currentUser = _mapUserEntityToAppUser(updatedUserEntity).copyWith(
        name: trimmedName,
        avatarUrl: (trimmedAvatar != null && trimmedAvatar.isNotEmpty)
            ? trimmedAvatar
            : _currentUser?.avatarUrl,
        district: (trimmedDistrict != null && trimmedDistrict.isNotEmpty)
            ? trimmedDistrict
            : _currentUser?.district,
        address: (trimmedAddress != null && trimmedAddress.isNotEmpty)
            ? trimmedAddress
            : _currentUser?.address,
        latitude: latitude ?? _currentUser?.latitude,
        longitude: longitude ?? _currentUser?.longitude,
      );
      debugPrint(
        '✅ [AUTH] Profile updated on server: ${_currentUser?.name} | District: ${_currentUser?.district} | Address: ${_currentUser?.address} | (${_currentUser?.latitude}, ${_currentUser?.longitude})',
      );
      _isLoading = false;
      notifyListeners();
      _syncNotificationsForCurrentUser(activeToken);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Submits KYC documents (NID front, NID back, NID number) to POST /api/v1/auth/kyc/submit.
  Future<bool> submitKyc({
    required String nidNumber,
    required UploadFileItem nidFront,
    required UploadFileItem nidBack,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    String? activeToken = _token ?? await _storageService.getAccessToken();
    if (activeToken == null || activeToken.isEmpty) {
      _errorMessage = 'User not authenticated.';
      _isLoading = false;
      notifyListeners();
      return false;
    }

    final trimmedNid = nidNumber.trim();
    final repo = _authRepository ?? AuthRepositoryImpl();

    try {
      UserEntity kycResult;
      try {
        kycResult = await repo.submitKyc(
          token: activeToken,
          nidNumber: trimmedNid,
          nidFront: nidFront,
          nidBack: nidBack,
        );
      } on TokenExpiredException catch (_) {
        final refreshedToken = await refreshAccessToken();
        if (refreshedToken == null || refreshedToken.isEmpty) {
          rethrow;
        }
        activeToken = refreshedToken;
        kycResult = await repo.submitKyc(
          token: activeToken,
          nidNumber: trimmedNid,
          nidFront: nidFront,
          nidBack: nidBack,
        );
      }

      if (_currentUser != null) {
        _currentUser = _currentUser!.copyWith(
          nidNumber: kycResult.nidNumber ?? trimmedNid,
          nidFrontUrl: kycResult.nidFrontUrl ?? _currentUser?.nidFrontUrl,
          nidBackUrl: kycResult.nidBackUrl ?? _currentUser?.nidBackUrl,
          kycStatus: kycResult.kycStatus ?? 'pending',
          isVerified: kycResult.isVerified || _currentUser!.isVerified,
        );
      }

      // Refresh full profile from /users/me to sync server-stored URLs & status
      await fetchCurrentUser(activeToken);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics(String appLocale) async {
    final authDesc = appLocale == 'bn'
        ? 'বায়োমেট্রিক ব্যবহার করে লগইন করুন'
        : 'Login using biometrics';

    try {
      final canAuthenticateWithBiometrics = await _localAuth.canCheckBiometrics;
      final canAuthenticate =
          canAuthenticateWithBiometrics || await _localAuth.isDeviceSupported();

      if (!canAuthenticate) return false;

      return await _localAuth.authenticate(
        localizedReason: authDesc,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } catch (e) {
      return false;
    }
  }
}
