import 'package:chashibhai/features/account/presentation/state/app_state_provider.dart';
import 'package:chashibhai/features/admin/data/datasources/admin_remote_data_source.dart';
import 'package:chashibhai/features/admin/data/models/admin_dashboard_model.dart';
import 'package:chashibhai/features/admin/data/models/admin_user_model.dart';
import 'package:chashibhai/features/admin/data/models/admin_wallet_model.dart';
import 'package:chashibhai/features/admin/presentation/providers/admin_dashboard_provider.dart';
import 'package:chashibhai/features/admin/presentation/providers/admin_wallet_provider.dart';
import 'package:chashibhai/features/admin/presentation/views/admin_dashboard_screen.dart';
import 'package:chashibhai/features/admin/presentation/widgets/admin_dashboard_charts.dart';
import 'package:chashibhai/features/auth/presentation/state/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class _FakeAdminRemoteDataSource implements AdminRemoteDataSource {
  final AdminDashboardModel dashboard;
  final AdminWalletsResponseModel wallets;
  final AdminWalletRequestsResponseModel requests;

  _FakeAdminRemoteDataSource({
    required this.dashboard,
    required this.wallets,
    required this.requests,
  });

  @override
  Future<AdminDashboardModel> getDashboardData({String? token}) async =>
      dashboard;

  @override
  Future<AdminWalletsResponseModel> getWallets({
    String status = 'active',
    int page = 1,
    int limit = 20,
    String? token,
  }) async => wallets;

  @override
  Future<AdminWalletRequestsResponseModel> getWalletRequests({
    String type = 'all',
    String status = 'all',
    String? userId,
    String? search,
    int page = 1,
    int limit = 20,
    String? token,
  }) async => requests;

  @override
  Future<AdminWalletRequestModel> getWalletRequestById({
    required String requestId,
    String? token,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AdminUsersResponseModel> getUsers({
    String? role,
    bool? isVerified,
    bool? isBanned,
    String? search,
    String sortBy = 'created_at',
    String sortOrder = 'desc',
    int page = 1,
    int limit = 20,
    String? token,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<bool> verifyUser({
    required String userId,
    required bool isVerified,
    String? reason,
    String? token,
  }) async => true;

  @override
  Future<bool> banUser({
    required String userId,
    required bool isBanned,
    String? reason,
    String? token,
  }) async => true;

  @override
  Future<AdminWalletRequestModel?> verifyWalletRequest({
    required String requestId,
    required String status,
    String? transactionId,
    String? adminNote,
    String? token,
  }) async => null;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('PlatformFinancialSnapshotCard', () {
    testWidgets(
      'renders donut and bar chart modes with interactive selection on mobile and desktop',
      (tester) async {
        for (final size in const [Size(360, 820), Size(1280, 900)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('fin-${size.width}'),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: PlatformFinancialSnapshotCard(
                    totalRevenue: 145000,
                    activeEscrow: 82000,
                    availableFloat: 210000,
                    combinedPool: 292000,
                    walletsTotal: 64,
                    activeWalletsCount: 61,
                    frozenWalletsCount: 3,
                    pendingTotal: 4,
                    isBangla: false,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Platform Financial Snapshot'), findsOneWidget);
          expect(find.text('Capital Composition'), findsOneWidget);
          expect(find.text('Gross Platform Revenue'), findsOneWidget);
          expect(find.text('Active Escrow Pool'), findsOneWidget);
          expect(find.text('Available User Float'), findsOneWidget);

          // Select a breakdown item and verify Reset button appears
          await tester.tap(find.text('Gross Platform Revenue'));
          await tester.pumpAndSettle();
          expect(find.text('Reset'), findsOneWidget);

          // Switch to Comparison bar chart mode
          await tester.tap(find.text('Comparison'));
          await tester.pumpAndSettle();
          expect(find.text('Financial Comparison'), findsOneWidget);

          // Switch back to Allocation donut mode
          await tester.tap(find.text('Allocation'));
          await tester.pumpAndSettle();
          expect(find.text('Capital Composition'), findsOneWidget);
        }
      },
    );

    testWidgets('handles all-zero financial metrics and Bangla locale cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: PlatformFinancialSnapshotCard(
                totalRevenue: 0,
                activeEscrow: 0,
                availableFloat: 0,
                combinedPool: 0,
                walletsTotal: 0,
                activeWalletsCount: 0,
                frozenWalletsCount: 0,
                pendingTotal: 0,
                isBangla: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('আর্থিক ও প্ল্যাটফর্ম সারসংক্ষেপ'), findsOneWidget);
      expect(find.text('সব কার্যক্রম স্বাভাবিক'), findsOneWidget);
    });
  });

  group('KpiAnalyticsPanel', () {
    testWidgets(
      'renders operations bar chart & radial rings, supports scale toggle and navigation',
      (tester) async {
        int? navigatedTab;
        for (final size in const [Size(360, 820), Size(1280, 900)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('kpi-${size.width}'),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: KpiAnalyticsPanel(
                    totalUsers: 420,
                    totalFarmers: 250,
                    totalBuyers: 155,
                    activeProducts: 380,
                    activeOrders: 48,
                    pendingKyc: 7,
                    activeEscrow: 90000,
                    combinedPool: 300000,
                    isBangla: false,
                    onNavigateToTab: (tab) => navigatedTab = tab,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('KPI Operations Overview'), findsOneWidget);
          expect(find.text('Platform Ratios & Health'), findsOneWidget);

          // Toggle Balanced scale
          await tester.tap(find.text('Balanced'));
          await tester.pumpAndSettle();

          // Tap radial legend item
          await tester.tap(find.text('Farmer Network'));
          await tester.pumpAndSettle();

          // Tap Open -> callback
          await tester.tap(find.text('Open →'));
          await tester.pumpAndSettle();
          expect(navigatedTab, 1);
        }
      },
    );
  });

  group('AdminDashboardScreen integration', () {
    testWidgets(
      'renders financial snapshot chart, KPI charts, and micro-gauged KPI cards without overflow',
      (tester) async {
        final fakeSource = _FakeAdminRemoteDataSource(
          dashboard: const AdminDashboardModel(
            totalUsers: 320,
            totalFarmers: 190,
            totalBuyers: 120,
            activeProducts: 245,
            activeOrders: 34,
            totalRevenue: 185000,
            pendingKyc: 5,
            activeEscrow: 64000,
          ),
          wallets: const AdminWalletsResponseModel(
            wallets: [],
            summary: AdminWalletsSummaryModel(
              totalWallets: 95,
              totalAvailableBalance: 240000,
              totalLockedBalance: 64000,
              totalBalance: 304000,
              activeCount: 92,
              frozenCount: 3,
            ),
            total: 95,
          ),
          requests: const AdminWalletRequestsResponseModel(
            requests: [],
            total: 0,
            pendingCount: 2,
          ),
        );

        for (final size in const [Size(640, 900), Size(1280, 900)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MultiProvider(
              key: ValueKey('dash-${size.width}'),
              providers: [
                ChangeNotifierProvider(create: (_) => AppStateProvider()),
                ChangeNotifierProvider(create: (_) => AuthProvider()),
                ChangeNotifierProvider(
                  create: (_) => AdminDashboardProvider(dataSource: fakeSource),
                ),
                ChangeNotifierProvider(
                  create: (_) => AdminWalletProvider(dataSource: fakeSource),
                ),
              ],
              child: const MaterialApp(home: AdminDashboardScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(PlatformFinancialSnapshotCard), findsOneWidget);
          expect(find.byType(KpiAnalyticsPanel), findsOneWidget);
          expect(find.byType(MiniRingGauge), findsNWidgets(4));
          expect(find.byType(MiniSegmentedBar), findsNWidgets(4));
          expect(find.text('Key Performance Indicators'), findsOneWidget);
        }
      },
    );
  });
}
