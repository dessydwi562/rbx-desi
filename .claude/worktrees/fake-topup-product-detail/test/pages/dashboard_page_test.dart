import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:rbx_mobile_apps/auth/auth_service.dart';
import 'package:rbx_mobile_apps/models/user.dart';
import 'package:rbx_mobile_apps/pages/dashboard_page.dart';
import 'package:rbx_mobile_apps/pages/product_detail_page.dart';
import 'package:rbx_mobile_apps/providers/auth_provider.dart';
import 'package:rbx_mobile_apps/services/license_service.dart';
import 'package:rbx_mobile_apps/services/user_service.dart';

class _CannedAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode({'licenses': []})),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  User? _user;
  bool _isLoading;

  FakeAuthProvider({User? user, bool isLoading = false})
    : _user = user,
      _isLoading = isLoading;

  @override
  User? get user => _user;

  @override
  bool get isLoading => _isLoading;

  @override
  bool get isAuthenticated => _user != null;

  @override
  AuthService get authService => throw UnimplementedError();

  @override
  UserService get userService => throw UnimplementedError();

  @override
  Future<void> init() async {}

  @override
  Future<bool> loginWithGoogle() async => true;

  @override
  Future<bool> loginWithDiscord() async => true;

  @override
  Future<void> refreshUser() async {}

  @override
  void applyFakeTopUp(int amount) {
    final current = _user;
    if (current == null) return;
    _user = current.copyWith(
      walletBalance: current.walletBalance + amount,
      totalTopUp: current.totalTopUp + amount,
    );
    notifyListeners();
  }

  @override
  Future<void> logout() async {
    _user = null;
    notifyListeners();
  }
}

User _createTestUser() {
  return User.fromJson({
    'id': 'test-user-id',
    'publicId': 'ACC-IDN-2606-000001',
    'email': 'test@example.com',
    'displayName': 'Test User',
    'fullName': 'Test User Full',
    'avatarUrl': null,
    'lastLoginAt': '2026-06-01T00:00:00.000Z',
    'lastLoginProvider': 'DISCORD',
    'role': 'USER',
    'walletBalance': 75000,
    'totalTopUp': 100000,
    'totalSpent': 25000,
    'robloxUserId': '123456789',
    'freeAudio': {
      'dateKey': '2026-06-08',
      'usedToday': 1,
      'dailyLimit': 3,
      'paidAudioCost': 2000,
    },
    'providers': ['DISCORD'],
  });
}

Widget _wrap(Widget child, {required FakeAuthProvider provider}) {
  final dio = Dio()..httpClientAdapter = _CannedAdapter();
  return MaterialApp(
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: provider),
        Provider<LicenseService>.value(value: LicenseService(dio: dio)),
      ],
      child: Scaffold(body: child),
    ),
  );
}

Widget _wrapWithRouter({required FakeAuthProvider provider}) {
  final dio = Dio()..httpClientAdapter = _CannedAdapter();
  final router = GoRouter(
    initialLocation: '/dashboard',
    routes: [
      GoRoute(
        path: '/dashboard',
        builder: (_, __) => MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: provider),
            Provider<LicenseService>.value(value: LicenseService(dio: dio)),
          ],
          child: const Scaffold(body: DashboardPage()),
        ),
      ),
      GoRoute(
        path: '/products/:slug',
        builder: (_, state) =>
            ProductDetailPage(slug: state.pathParameters['slug']!),
      ),
    ],
  );

  return MaterialApp.router(routerConfig: router);
}

void main() {
  group('DashboardPage', () {
    testWidgets('shows greeting with user display name', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const DashboardPage(), provider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Hello, Test User!'), findsOneWidget);
      expect(find.text('Welcome back to RBX Royale.'), findsOneWidget);
    });

    testWidgets('shows wallet balance formatted in Rupiah', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const DashboardPage(), provider: provider));
      await tester.pumpAndSettle();

      expect(find.textContaining('75.000'), findsWidgets);
    });

    testWidgets('shows audio quota', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const DashboardPage(), provider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Audio Quota'), findsOneWidget);
      expect(find.text('Free audio today'), findsOneWidget);
    });

    testWidgets('shows quick action buttons', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const DashboardPage(), provider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Quick Actions'), findsOneWidget);
      expect(find.text('Top Up'), findsWidgets);
      expect(find.text('Profile'), findsWidgets);
    });

    testWidgets('tapping featured product opens product detail', (
      tester,
    ) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrapWithRouter(provider: provider));
      await tester.pumpAndSettle();

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -700),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('UI System Pro'));
      await tester.pumpAndSettle();

      expect(find.text('License Pricing'), findsOneWidget);
      expect(find.text('Buy Personal'), findsOneWidget);
    });

    testWidgets('shows loading when user is null', (tester) async {
      final provider = FakeAuthProvider(user: null);

      await tester.pumpWidget(_wrap(const DashboardPage(), provider: provider));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsAtLeastNWidgets(1));
    }, skip: true);
  });
}
