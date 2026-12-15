import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

import 'package:chashibhai/core/models/mock_data.dart';
import 'package:chashibhai/core/models/models.dart';
import 'package:chashibhai/core/utils/auth_guard.dart';
import 'package:chashibhai/core/utils/storage_service.dart';
import 'package:chashibhai/features/account/presentation/state/app_state_provider.dart';
import 'package:chashibhai/features/account/presentation/state/review_provider.dart';
import 'package:chashibhai/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:chashibhai/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:chashibhai/features/auth/domain/entities/auth_flow_result.dart';
import 'package:chashibhai/features/auth/domain/usecases/get_me_usecase.dart';
import 'package:chashibhai/features/auth/domain/usecases/login_or_register_usecase.dart';
import 'package:chashibhai/features/auth/domain/usecases/login_usecase.dart';
import 'package:chashibhai/features/auth/domain/usecases/logout_usecase.dart';
import 'package:chashibhai/features/auth/domain/usecases/refresh_token_usecase.dart';
import 'package:chashibhai/features/auth/domain/usecases/register_usecase.dart';
import 'package:chashibhai/features/auth/domain/usecases/update_profile_usecase.dart';
import 'package:chashibhai/features/auth/presentation/providers/auth_provider.dart';
import 'package:chashibhai/features/auth/presentation/widgets/auth_dialog.dart';
import 'package:chashibhai/features/buyer/presentation/state/demand_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/negotiation_provider.dart';
import 'package:chashibhai/features/buyer/presentation/state/product_provider.dart';
import 'package:chashibhai/features/buyer/presentation/views/buyer_home.dart';
import 'package:chashibhai/features/farmer/presentation/views/farmer_dashboard.dart';
import 'package:chashibhai/features/group/presentation/state/group_provider.dart';
import 'package:chashibhai/features/notification/presentation/state/notification_provider.dart';
import 'package:chashibhai/features/splash/presentation/views/splash_screen.dart';
import 'package:chashibhai/features/wallet/presentation/state/order_provider.dart';
import 'package:chashibhai/main.dart';

class TestBackendUser {
  final String id;
  final String phone;
  final String password;
  final String name;
  final String role; // 'farmer' or 'buyer'

  TestBackendUser({
    required this.id,
    required this.phone,
    required this.password,
    required this.name,
    required this.role,
  });
}

class MockAuthHttpClient implements HttpClient {
  final Map<String, TestBackendUser> usersByPhone = {};
  final Map<String, TestBackendUser> usersByAccessToken = {};

  int loginOrRegisterCalls = 0;
  int getMeCalls = 0;
  final List<Map<String, dynamic>> capturedBodies = [];

  bool simulateNetworkError = false;
  bool simulateTimeout = false;
  Duration artificialDelay = Duration.zero;

  @override
  Duration? connectionTimeout;
  @override
  bool autoUncompress = true;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  void seedUser({
    required String id,
    required String phone,
    required String password,
    required String name,
    required String role,
  }) {
    final user = TestBackendUser(
      id: id,
      phone: phone,
      password: password,
      name: name,
      role: role.toLowerCase(),
    );
    usersByPhone[phone] = user;
  }

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    if (simulateNetworkError) {
      throw const SocketException('Network unreachable');
    }
    if (simulateTimeout) {
      throw TimeoutException('Timed out');
    }
    if (url.path.endsWith('/auth/login-or-register')) {
      loginOrRegisterCalls++;
      return _MockAuthPostRequest(this, url);
    }
    if (url.path.endsWith('/auth/logout')) {
      return _MockSimpleRequest(200, jsonEncode({'success': true}), url);
    }
    return _MockSimpleRequest(200, jsonEncode({'success': true, 'data': []}), url);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    if (simulateNetworkError) {
      throw const SocketException('Network unreachable');
    }
    if (simulateTimeout) {
      throw TimeoutException('Timed out');
    }
    if (url.path.endsWith('/users/me')) {
      getMeCalls++;
      return _MockGetMeRequest(this, url);
    }
    return _MockSimpleRequest(200, jsonEncode({'success': true, 'data': []}), url);
  }

  @override
  void addCredentials(Uri url, String realm, HttpClientCredentials credentials) {}
  @override
  void addProxyCredentials(String host, int port, String realm, HttpClientCredentials credentials) {}
  @override
  set authenticate(Future<bool> Function(Uri url, String scheme, String? realm)? f) {}
  @override
  set authenticateProxy(Future<bool> Function(String host, int port, String scheme, String? realm)? f) {}
  @override
  set badCertificateCallback(bool Function(X509Certificate cert, String host, int port)? callback) {}
  @override
  void close({bool force = false}) {}
  @override
  set connectionFactory(Future<ConnectionTask<Socket>> Function(Uri url, String? proxyHost, int? proxyPort)? f) {}
  @override
  set findProxy(String Function(Uri url)? f) {}
  @override
  set keyLog(Function(String line)? callback) {}
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _MockSimpleRequest(200, jsonEncode({'success': true, 'data': []}), url);
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> patchUrl(Uri url) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> putUrl(Uri url) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> headUrl(Uri url) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> get(String host, int port, String path) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> post(String host, int port, String path) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> put(String host, int port, String path) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> delete(String host, int port, String path) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> patch(String host, int port, String path) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> head(String host, int port, String path) async => throw UnimplementedError();
  @override
  Future<HttpClientRequest> open(String method, String host, int port, String path) async => throw UnimplementedError();
}

class _MockHttpHeaders implements HttpHeaders {
  final Map<String, String> _map = {};

  String? getHeader(String name) => _map[name.toLowerCase()];

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = value.toString();
  }

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = value.toString();
  }

  @override
  List<String>? operator [](String name) {
    final val = _map[name.toLowerCase()];
    return val != null ? [val] : null;
  }

  @override
  String? value(String name) => _map[name.toLowerCase()];

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _map.forEach((k, v) => action(k, [v]));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockAuthPostRequest implements HttpClientRequest {
  final MockAuthHttpClient client;
  @override
  final Uri uri;
  final _MockHttpHeaders _headers = _MockHttpHeaders();
  final List<int> _bodyBytes = [];

  _MockAuthPostRequest(this.client, this.uri);

  @override
  HttpHeaders get headers => _headers;

  @override
  void add(List<int> data) => _bodyBytes.addAll(data);

  @override
  void write(Object? obj) {
    if (obj != null) _bodyBytes.addAll(utf8.encode(obj.toString()));
  }

  @override
  Future<HttpClientResponse> close() async {
    if (client.artificialDelay > Duration.zero) {
      await Future.delayed(client.artificialDelay);
    }

    final decoded = jsonDecode(utf8.decode(_bodyBytes)) as Map<String, dynamic>;
    client.capturedBodies.add(decoded);

    final phone = (decoded['phone'] ?? '').toString().trim();
    final password = (decoded['password'] ?? '').toString();
    final name = decoded['name']?.toString().trim();
    final role = decoded['role']?.toString().trim();

    if (password.length < 8) {
      return _MockHttpResponse(
        400,
        jsonEncode({
          'success': false,
          'error': 'password must be at least 8 characters long',
          'statusCode': 400,
        }),
      );
    }

    final hasName = name != null && name.isNotEmpty;
    final hasRole = role != null && role.isNotEmpty;
    if (hasName != hasRole) {
      return _MockHttpResponse(
        400,
        jsonEncode({
          'success': false,
          'error': 'Both name and role (FARMER or BUYER) are required to complete registration',
          'statusCode': 400,
        }),
      );
    }

    if (hasRole && role != 'FARMER' && role != 'BUYER') {
      return _MockHttpResponse(
        400,
        jsonEncode({
          'success': false,
          'error': 'role must be either FARMER or BUYER',
          'statusCode': 400,
        }),
      );
    }

    final existing = client.usersByPhone[phone];

    // Existing user
    if (existing != null) {
      if (hasName && hasRole) {
        return _MockHttpResponse(
          409,
          jsonEncode({
            'success': false,
            'code': 'PHONE_ALREADY_EXISTS',
            'error': 'Phone number is already registered',
            'statusCode': 409,
          }),
        );
      }

      if (existing.password != password) {
        return _MockHttpResponse(
          401,
          jsonEncode({
            'success': false,
            'code': 'INVALID_CREDENTIALS',
            'error': 'Invalid phone number or password',
            'statusCode': 401,
          }),
        );
      }

      final accessToken = 'access_${existing.id}';
      final refreshToken = 'refresh_${existing.id}';
      client.usersByAccessToken[accessToken] = existing;

      return _MockHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': {
            'status': 'LOGIN_SUCCESS',
            'requiresRegistration': false,
            'accessToken': accessToken,
            'refreshToken': refreshToken,
            'user': {
              'id': existing.id,
              'name': existing.name,
              'phone': existing.phone,
              'role': existing.role,
              'isVerified': true,
            },
          },
        }),
      );
    }

    // New user - initial login step
    if (!hasName && !hasRole) {
      return _MockHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': {
            'status': 'REGISTRATION_REQUIRED',
            'requiresRegistration': true,
            'phone': phone,
            'message': 'Account not found. Please complete registration.',
          },
        }),
      );
    }

    // New user - completion step
    final newUser = TestBackendUser(
      id: 'user_${client.usersByPhone.length + 1}',
      phone: phone,
      password: password,
      name: name!,
      role: role!.toLowerCase(),
    );
    client.usersByPhone[phone] = newUser;
    final accessToken = 'access_${newUser.id}';
    final refreshToken = 'refresh_${newUser.id}';
    client.usersByAccessToken[accessToken] = newUser;

    return _MockHttpResponse(
      201,
      jsonEncode({
        'success': true,
        'data': {
          'status': 'REGISTRATION_SUCCESS',
          'requiresRegistration': false,
          'accessToken': accessToken,
          'refreshToken': refreshToken,
          'user': {
            'id': newUser.id,
            'name': newUser.name,
            'phone': newUser.phone,
            'role': newUser.role,
            'isVerified': false,
          },
        },
      }),
    );
  }

  @override
  bool bufferOutput = true;
  @override
  int contentLength = 0;
  @override
  Encoding encoding = utf8;
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = true;
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future addStream(Stream<List<int>> stream) async => stream.forEach(add);
  @override
  HttpConnectionInfo? get connectionInfo => null;
  @override
  List<Cookie> get cookies => [];
  @override
  Future<HttpClientResponse> get done => close();
  @override
  Future flush() async {}
  @override
  String get method => 'POST';
  @override
  void writeAll(Iterable objects, [String separator = '']) {}
  @override
  void writeCharCode(int charCode) {}
  @override
  void writeln([Object? obj = '']) {}
  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}
}

class _MockGetMeRequest implements HttpClientRequest {
  final MockAuthHttpClient client;
  @override
  final Uri uri;
  final _MockHttpHeaders _headers = _MockHttpHeaders();

  _MockGetMeRequest(this.client, this.uri);

  @override
  HttpHeaders get headers => _headers;

  @override
  void add(List<int> data) {}
  @override
  void write(Object? obj) {}

  @override
  Future<HttpClientResponse> close() async {
    final authHeader =
        _headers.getHeader('authorization') ?? _headers.getHeader('Authorization');
    final token = authHeader?.replaceFirst('Bearer ', '').trim() ?? '';
    final user = client.usersByAccessToken[token];
    if (user == null) {
      return _MockHttpResponse(
        401,
        jsonEncode({
          'success': false,
          'error': 'Unauthorized',
          'statusCode': 401,
        }),
      );
    }

    return _MockHttpResponse(
      200,
      jsonEncode({
        'success': true,
        'data': {
          'id': user.id,
          'name': user.name,
          'phone': user.phone,
          'role': user.role,
          'rating': 4.7,
          'walletBalance': 1500.0,
          'isVerified': true,
        },
      }),
    );
  }

  @override
  bool bufferOutput = true;
  @override
  int contentLength = 0;
  @override
  Encoding encoding = utf8;
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = true;
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future addStream(Stream<List<int>> stream) async {}
  @override
  HttpConnectionInfo? get connectionInfo => null;
  @override
  List<Cookie> get cookies => [];
  @override
  Future<HttpClientResponse> get done => close();
  @override
  Future flush() async {}
  @override
  String get method => 'GET';
  @override
  void writeAll(Iterable objects, [String separator = '']) {}
  @override
  void writeCharCode(int charCode) {}
  @override
  void writeln([Object? obj = '']) {}
  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}
}

class _MockSimpleRequest implements HttpClientRequest {
  final int statusCode;
  final String body;
  @override
  final Uri uri;
  final _MockHttpHeaders _headers = _MockHttpHeaders();

  _MockSimpleRequest(this.statusCode, this.body, this.uri);

  @override
  HttpHeaders get headers => _headers;
  @override
  void add(List<int> data) {}
  @override
  void write(Object? obj) {}
  @override
  Future<HttpClientResponse> close() async => _MockHttpResponse(statusCode, body);
  @override
  bool bufferOutput = true;
  @override
  int contentLength = 0;
  @override
  Encoding encoding = utf8;
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = true;
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future addStream(Stream<List<int>> stream) async {}
  @override
  HttpConnectionInfo? get connectionInfo => null;
  @override
  List<Cookie> get cookies => [];
  @override
  Future<HttpClientResponse> get done => close();
  @override
  Future flush() async {}
  @override
  String get method => 'GET';
  @override
  void writeAll(Iterable objects, [String separator = '']) {}
  @override
  void writeCharCode(int charCode) {}
  @override
  void writeln([Object? obj = '']) {}
  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}
}

class _MockHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final String responseBody;

  _MockHttpResponse(this.statusCode, this.responseBody);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream.value(utf8.encode(responseBody)).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  HttpHeaders get headers => _MockHttpHeaders();
  @override
  int get contentLength => utf8.encode(responseBody).length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Error';
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _OfflineHttpOverrides extends HttpOverrides {
  final MockAuthHttpClient mockClient;
  _OfflineHttpOverrides(this.mockClient);

  @override
  HttpClient createHttpClient(SecurityContext? context) => mockClient;
}

AuthProvider _createAuthProvider(MockAuthHttpClient client) {
  final dataSource = AuthRemoteDataSourceImpl(client: client);
  final repository = AuthRepositoryImpl(remoteDataSource: dataSource);
  return AuthProvider(
    loginOrRegisterUseCase: LoginOrRegisterUseCase(repository),
    registerUseCase: RegisterUseCase(repository),
    loginUseCase: LoginUseCase(repository),
    getMeUseCase: GetMeUseCase(repository),
    refreshTokenUseCase: RefreshTokenUseCase(repository),
    logoutUseCase: LogoutUseCase(repository),
    updateProfileUseCase: UpdateProfileUseCase(repository),
  );
}

Widget _wrapWithApp({
  required Widget home,
  required AuthProvider authProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ChangeNotifierProvider(create: (_) => ProductProvider()),
      ChangeNotifierProvider(create: (_) => GroupProvider()),
      ChangeNotifierProvider(create: (_) => DemandProvider()),
      ChangeNotifierProvider(create: (_) => OrderProvider()),
      ChangeNotifierProvider(create: (_) => AppStateProvider()),
      ChangeNotifierProvider(create: (_) => ReviewProvider()),
      ChangeNotifierProvider(create: (_) => NegotiationProvider()),
      ChangeNotifierProvider(create: (_) => NotificationProvider()),
    ],
    child: MaterialApp(home: home),
  );
}

Widget _buildAuthDialogHost({
  required AuthProvider authProvider,
  UserRole? requiredRole,
  String? actionName,
}) {
  return _wrapWithApp(
    authProvider: authProvider,
    home: Builder(
      builder: (context) => Scaffold(
        body: Stack(
          children: [
            const AuthWrapper(),
            Positioned(
              bottom: 16,
              right: 16,
              child: ElevatedButton(
                key: const Key('open_auth_dialog'),
                onPressed: () => AuthDialog.show(
                  context,
                  requiredRole: requiredRole,
                  actionName: actionName,
                ),
                child: const Text('Open Auth'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final tempDir = Directory.systemTemp.createTempSync('hive_unified_auth_');

  setUpAll(() async {
    Hive.init(tempDir.path);
    await StorageService().init();
  });

  tearDownAll(() async {
    HttpOverrides.global = null;
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    await StorageService().clearAuthData();
  });

  testWidgets('1 & 9. Existing Farmer phone + correct password via AuthDialog -> LOGIN_SUCCESS, Hive tokens, /users/me, FarmerDashboard', (tester) async {
    final mockClient = MockAuthHttpClient()
      ..seedUser(
        id: 'farmer_1',
        phone: '01712345678',
        password: 'password123',
        name: 'Rafiq Farmer',
        role: 'farmer',
      );
    HttpOverrides.global = _OfflineHttpOverrides(mockClient);
    final authProvider = _createAuthProvider(mockClient);

    await tester.pumpWidget(_buildAuthDialogHost(authProvider: authProvider));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_auth_dialog')));
    await tester.pumpAndSettle();
    expect(find.byType(AuthDialog), findsOneWidget);

    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(0),
      '01712345678',
    );
    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(1),
      'password123',
    );
    await tester.tap(
      find.descendant(of: find.byType(AuthDialog), matching: find.text('Continue')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AuthDialog), findsNothing);
    expect(mockClient.loginOrRegisterCalls, 1);
    expect(mockClient.getMeCalls, greaterThanOrEqualTo(1));
    expect(mockClient.capturedBodies.first, {
      'phone': '01712345678',
      'password': 'password123',
    });
    expect(await StorageService().getAccessToken(), 'access_farmer_1');
    expect(await StorageService().getRefreshToken(), 'refresh_farmer_1');
    expect(authProvider.currentUser?.role, UserRole.farmer);
    expect(find.byType(FarmerDashboard), findsOneWidget);
  });

  testWidgets('2. Existing phone + incorrect password -> clear error inside AuthDialog, NEVER switches to registration', (tester) async {
    final mockClient = MockAuthHttpClient()
      ..seedUser(
        id: 'farmer_1',
        phone: '01712345678',
        password: 'password123',
        name: 'Rafiq Farmer',
        role: 'farmer',
      );
    HttpOverrides.global = _OfflineHttpOverrides(mockClient);
    final authProvider = _createAuthProvider(mockClient);

    await tester.pumpWidget(_buildAuthDialogHost(authProvider: authProvider));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_auth_dialog')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(0),
      '01712345678',
    );
    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(1),
      'wrongpass99',
    );
    await tester.tap(
      find.descendant(of: find.byType(AuthDialog), matching: find.text('Continue')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AuthDialog), findsOneWidget);
    expect(find.text('Complete Registration'), findsNothing);
    expect(find.text('Invalid phone number or password'), findsWidgets);
    expect(authProvider.isAuthenticated, isFalse);
    expect(await StorageService().getAccessToken(), isNull);
  });

  testWidgets('3, 4 & 10. New phone -> Registration completion inside same AuthDialog (Name & Buyer role only) -> auto-login & BuyerHomeScreen', (tester) async {
    final mockClient = MockAuthHttpClient();
    HttpOverrides.global = _OfflineHttpOverrides(mockClient);
    final authProvider = _createAuthProvider(mockClient);

    await tester.pumpWidget(_buildAuthDialogHost(authProvider: authProvider));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_auth_dialog')));
    await tester.pumpAndSettle();

    // Step 1: Enter new phone + password & tap Continue
    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(0),
      '01812345678',
    );
    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(1),
      'secure1234',
    );
    await tester.tap(
      find.descendant(of: find.byType(AuthDialog), matching: find.text('Continue')),
    );
    await tester.pumpAndSettle();

    // Step 2 Case B: Transitioned inside the same AuthDialog to completion mode (no role selector shown; dynamically set from browseRole/BUYER)
    expect(find.byType(AuthDialog), findsOneWidget);
    expect(find.text('Complete Registration'), findsOneWidget);
    expect(find.text('Select Your Role'), findsNothing);
    expect(find.text('01812345678'), findsOneWidget);
    // Only Name TextFormField is rendered (Phone & Password fields are preserved)
    expect(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)),
      findsOneWidget,
    );

    // Step 3: Enter Name and submit (role Buyer is already dynamically set)
    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).first,
      'Karim Buyer',
    );
    final registerBuyerBtn = find.descendant(
      of: find.byType(AuthDialog),
      matching: find.text('Register (Buyer)'),
    );
    await tester.ensureVisible(registerBuyerBtn);
    await tester.pumpAndSettle();
    await tester.tap(registerBuyerBtn);
    await tester.pumpAndSettle();

    expect(find.byType(AuthDialog), findsNothing);
    expect(mockClient.loginOrRegisterCalls, 2);
    expect(mockClient.capturedBodies[1], {
      'phone': '01812345678',
      'password': 'secure1234',
      'name': 'Karim Buyer',
      'role': 'BUYER',
    });
    expect(mockClient.getMeCalls, greaterThanOrEqualTo(1));
    expect(await StorageService().getAccessToken(), 'access_user_1');
    expect(await StorageService().getRefreshToken(), 'refresh_user_1');
    expect(authProvider.currentUser?.role, UserRole.buyer);
    expect(find.byType(BuyerHomeScreen), findsOneWidget);
  });

  testWidgets('3b. Dynamic role auto-selection: Add Product (UserRole.farmer) auto-selects Farmer in AuthDialog', (tester) async {
    final mockClient = MockAuthHttpClient();
    HttpOverrides.global = _OfflineHttpOverrides(mockClient);
    final authProvider = _createAuthProvider(mockClient);

    await tester.pumpWidget(
      _buildAuthDialogHost(
        authProvider: authProvider,
        requiredRole: UserRole.farmer,
        actionName: 'add a new product listing',
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_auth_dialog')));
    await tester.pumpAndSettle();

    expect(find.text('Role: Seller (Farmer)'), findsOneWidget);

    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(0),
      '01912345678',
    );
    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(1),
      'secret1234',
    );
    await tester.tap(
      find.descendant(of: find.byType(AuthDialog), matching: find.text('Continue')),
    );
    await tester.pumpAndSettle();

    // Dynamically set to Farmer with no Select Role cards shown
    expect(find.text('Select Your Role'), findsNothing);
    expect(find.text('Register (Farmer)'), findsOneWidget);

    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).first,
      'Jamal Farmer',
    );
    final registerFarmerBtn = find.descendant(
      of: find.byType(AuthDialog),
      matching: find.text('Register (Farmer)'),
    );
    await tester.ensureVisible(registerFarmerBtn);
    await tester.pumpAndSettle();
    await tester.tap(registerFarmerBtn);
    await tester.pumpAndSettle();

    expect(find.byType(AuthDialog), findsNothing);
    expect(mockClient.loginOrRegisterCalls, 2);
    expect(mockClient.capturedBodies[1], {
      'phone': '01912345678',
      'password': 'secret1234',
      'name': 'Jamal Farmer',
      'role': 'FARMER',
    });
    expect(authProvider.currentUser?.role, UserRole.farmer);
    expect(find.byType(FarmerDashboard), findsOneWidget);
  });

  test('5. Duplicate registration -> proper Conflict error message', () async {
    final mockClient = MockAuthHttpClient()
      ..seedUser(
        id: 'farmer_1',
        phone: '01712345678',
        password: 'password123',
        name: 'Existing Farmer',
        role: 'farmer',
      );
    final authProvider = _createAuthProvider(mockClient);

    final result = await authProvider.loginOrRegister(
      phone: '01712345678',
      password: 'password123',
      name: 'Duplicate User',
      role: 'FARMER',
    );

    expect(result, isNull);
    expect(authProvider.errorMessage, 'Phone number is already registered');
    expect(authProvider.isAuthenticated, isFalse);
  });

  test('6. Invalid role -> backend validation error surfaced cleanly', () async {
    final mockClient = MockAuthHttpClient();
    final authProvider = _createAuthProvider(mockClient);

    final result = await authProvider.loginOrRegister(
      phone: '01899999999',
      password: 'password123',
      name: 'Invalid Role User',
      role: 'ADMIN',
    );

    expect(result, isNull);
    expect(authProvider.errorMessage, 'role must be either FARMER or BUYER');
    expect(authProvider.isAuthenticated, isFalse);
  });

  test('7. Network failure -> appropriate error message and loading reset', () async {
    final mockClient = MockAuthHttpClient()..simulateNetworkError = true;
    final authProvider = _createAuthProvider(mockClient);

    final result = await authProvider.loginOrRegister(
      phone: '01712345678',
      password: 'password123',
    );

    expect(result, isNull);
    expect(authProvider.isLoading, isFalse);
    expect(authProvider.errorMessage, contains('Cannot connect to server'));
  });

  testWidgets('8. App restart after successful login -> Hive tokens restore session via /users/me and navigate to dashboard', (tester) async {
    final mockClient = MockAuthHttpClient()
      ..seedUser(
        id: 'farmer_restart',
        phone: '01755555555',
        password: 'password123',
        name: 'Restart Farmer',
        role: 'farmer',
      );
    HttpOverrides.global = _OfflineHttpOverrides(mockClient);

    // 1. First session logs in and stores tokens in Hive
    final firstSessionAuth = _createAuthProvider(mockClient);
    final loginRes = await firstSessionAuth.loginOrRegister(
      phone: '01755555555',
      password: 'password123',
    );
    expect(loginRes?.status, AuthFlowStatus.loginSuccess);

    // 2. Simulate app restart with a fresh AuthProvider and SplashScreen
    final restartedAuth = _createAuthProvider(mockClient);
    expect(restartedAuth.currentUser, isNull);

    await tester.pumpWidget(_wrapWithApp(home: const SplashScreen(), authProvider: restartedAuth));
    await tester.pump(const Duration(milliseconds: 2200));
    await tester.pumpAndSettle();

    expect(restartedAuth.isAuthenticated, isTrue);
    expect(restartedAuth.currentUser?.name, 'Restart Farmer');
    expect(restartedAuth.userRole, UserRole.farmer);
    expect(find.byType(FarmerDashboard), findsOneWidget);
  });

  testWidgets('Duplicate API submission prevention on rapid double tap', (tester) async {
    final mockClient = MockAuthHttpClient()
      ..artificialDelay = const Duration(milliseconds: 120)
      ..seedUser(
        id: 'buyer_1',
        phone: '01722222222',
        password: 'password123',
        name: 'Quick Buyer',
        role: 'buyer',
      );
    HttpOverrides.global = _OfflineHttpOverrides(mockClient);
    final authProvider = _createAuthProvider(mockClient);

    await tester.pumpWidget(_buildAuthDialogHost(authProvider: authProvider));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_auth_dialog')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(0),
      '01722222222',
    );
    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(1),
      'password123',
    );

    // Rapidly tap Continue twice (button switches to CircularProgressIndicator & disables on 1st tap)
    final continueBtn = find.descendant(
      of: find.byType(AuthDialog),
      matching: find.byType(ElevatedButton),
    ).first;
    await tester.ensureVisible(continueBtn);
    await tester.pumpAndSettle();
    await tester.tap(continueBtn);
    await tester.pump();
    await tester.tap(continueBtn, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(mockClient.loginOrRegisterCalls, 1);
    expect(find.byType(BuyerHomeScreen), findsOneWidget);
  });

  test('Concurrent AuthProvider.loginOrRegister calls are deduplicated while in-flight', () async {
    final mockClient = MockAuthHttpClient()
      ..artificialDelay = const Duration(milliseconds: 50)
      ..seedUser(
        id: 'buyer_dedup',
        phone: '01733333333',
        password: 'password123',
        name: 'Dedup Buyer',
        role: 'buyer',
      );
    final authProvider = _createAuthProvider(mockClient);

    final results = await Future.wait([
      authProvider.loginOrRegister(phone: '01733333333', password: 'password123'),
      authProvider.loginOrRegister(phone: '01733333333', password: 'password123'),
    ]);

    expect(mockClient.loginOrRegisterCalls, 1);
    expect(results[0]?.status, AuthFlowStatus.loginSuccess);
    expect(results[1], isNull);
  });

  testWidgets('AuthGuard opens AuthDialog directly, auto-selects Farmer for Add Product, and completes registration', (tester) async {
    final mockClient = MockAuthHttpClient();
    HttpOverrides.global = _OfflineHttpOverrides(mockClient);
    final authProvider = _createAuthProvider(mockClient);
    bool? guardResult;

    await tester.pumpWidget(
      _wrapWithApp(
        authProvider: authProvider,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  guardResult = await AuthGuard.ensureAuthenticated(
                    context,
                    requiredRole: UserRole.farmer,
                    actionName: 'add a new product listing',
                  );
                },
                child: const Text('Add Product'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();

    expect(find.byType(AuthDialog), findsOneWidget);
    expect(find.text('Login or Register Required'), findsOneWidget);
    expect(find.text('Role: Seller (Farmer)'), findsOneWidget);

    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(0),
      '01612345678',
    );
    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).at(1),
      'pass1234',
    );
    await tester.tap(
      find.descendant(of: find.byType(AuthDialog), matching: find.text('Continue')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Complete Registration'), findsOneWidget);
    expect(find.text('Select Your Role'), findsNothing);
    expect(find.text('Register (Farmer)'), findsOneWidget);

    await tester.enterText(
      find.descendant(of: find.byType(AuthDialog), matching: find.byType(TextFormField)).first,
      'Kamal Farmer',
    );
    final registerBtn = find.descendant(
      of: find.byType(AuthDialog),
      matching: find.text('Register (Farmer)'),
    );
    await tester.ensureVisible(registerBtn);
    await tester.pumpAndSettle();
    await tester.tap(registerBtn);
    await tester.pumpAndSettle();

    expect(find.byType(AuthDialog), findsNothing);
    expect(guardResult, isTrue);
    expect(authProvider.currentUser?.role, UserRole.farmer);
  });

  testWidgets('AuthGuard role mismatch opens AuthDialog with Seller (Farmer) Account Required notice', (tester) async {
    final mockClient = MockAuthHttpClient();
    HttpOverrides.global = _OfflineHttpOverrides(mockClient);
    final authProvider = _createAuthProvider(mockClient)
      ..setCurrentUser(MockData.currentUser); // buyer
    bool? guardResult;

    await tester.pumpWidget(
      _wrapWithApp(
        authProvider: authProvider,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  guardResult = await AuthGuard.ensureAuthenticated(
                    context,
                    requiredRole: UserRole.farmer,
                    actionName: 'add a new product listing',
                  );
                },
                child: const Text('Add Product'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();

    expect(find.byType(AuthDialog), findsOneWidget);
    expect(find.text('Seller (Farmer) Account Required'), findsOneWidget);

    final cancelBtn = find.text('Cancel');
    await tester.ensureVisible(cancelBtn);
    await tester.pumpAndSettle();
    await tester.tap(cancelBtn);
    await tester.pumpAndSettle();

    expect(find.byType(AuthDialog), findsNothing);
    expect(guardResult, isFalse);
  });
}
