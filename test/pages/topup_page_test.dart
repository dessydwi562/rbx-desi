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
import 'package:rbx_mobile_apps/pages/topup_page.dart';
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
    'email': 'test@example.com',
    'displayName': 'Test User',
    'fullName': 'Test User Full',
    'role': 'USER',
    'walletBalance': 50000,
    'totalTopUp': 100000,
    'totalSpent': 50000,
    'freeAudio': {
      'dateKey': '2026-06-08',
      'usedToday': 0,
      'dailyLimit': 3,
      'paidAudioCost': 2000,
    },
    'providers': ['DISCORD'],
  });
}

Widget _wrap(Widget child, {required FakeAuthProvider provider}) {
  return MaterialApp(
    home: ChangeNotifierProvider<AuthProvider>.value(
      value: provider,
      child: Scaffold(body: child),
    ),
  );
}

Widget _wrapRouter({required FakeAuthProvider provider}) {
  final dio = Dio()..httpClientAdapter = _CannedAdapter();
  final router = GoRouter(
    initialLocation: '/topup',
    routes: [
      GoRoute(
        path: '/dashboard',
        builder: (_, __) => const Scaffold(body: DashboardPage()),
      ),
      GoRoute(
        path: '/topup',
        builder: (_, __) => const Scaffold(body: TopUpPage()),
      ),
    ],
  );

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: provider),
      Provider<LicenseService>.value(value: LicenseService(dio: dio)),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  group('TopUpPage', () {
    testWidgets('shows header and balance', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const TopUpPage(), provider: provider));

      expect(find.text('TOP UP'), findsOneWidget);
      expect(find.text('Top up via QRIS'), findsOneWidget);
      expect(find.textContaining('50.000'), findsWidgets);
    });

    testWidgets('shows input form with quick amounts', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const TopUpPage(), provider: provider));

      expect(find.text('Top-up amount'), findsOneWidget);
      expect(find.text('Quick amounts'), findsOneWidget);
      expect(find.text('Continue to QRIS'), findsOneWidget);

      expect(find.textContaining('10.000'), findsWidgets);
      expect(find.textContaining('25.000'), findsWidgets);
      expect(find.textContaining('50.000'), findsWidgets);
      expect(find.textContaining('100.000'), findsWidgets);
      expect(find.textContaining('250.000'), findsWidgets);
      expect(find.textContaining('500.000'), findsWidgets);
    });

    testWidgets('shows error when amount is below minimum', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const TopUpPage(), provider: provider));

      await tester.enterText(find.byType(TextField), '500');
      await tester.pump();

      await tester.tap(find.text('Continue to QRIS'));
      await tester.pump();

      expect(find.text('Minimum top up is Rp 1,000.'), findsOneWidget);
    });

    testWidgets('shows error when amount exceeds maximum', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const TopUpPage(), provider: provider));

      await tester.enterText(find.byType(TextField), '600000');
      await tester.pump();

      await tester.tap(find.text('Continue to QRIS'));
      await tester.pump();

      expect(find.text('Maximum QRIS amount is Rp 500,000.'), findsOneWidget);
    });

    testWidgets('fake QR flow credits balance and returns to dashboard', (
      tester,
    ) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrapRouter(provider: provider));

      await tester.enterText(find.byType(TextField), '25000');
      await tester.tap(find.text('Continue to QRIS'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Preparing QRIS payment...'), findsOneWidget);
      expect(find.text('Scan QR Code'), findsNothing);

      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Scan QR Code'), findsOneWidget);
      expect(find.text('Awaiting payment'), findsOneWidget);
      expect(find.text('I Already Paid'), findsOneWidget);

      await tester.ensureVisible(find.text('I Already Paid'));
      await tester.tap(find.text('I Already Paid'));
      await tester.pumpAndSettle();

      expect(find.text('Hello, Test User!'), findsOneWidget);
      expect(find.textContaining('75.000'), findsWidgets);
      expect(provider.user?.walletBalance, 75000);
      expect(provider.user?.totalTopUp, 125000);
    });

    testWidgets('shows loading when user is null', (tester) async {
      final provider = FakeAuthProvider(user: null);

      await tester.pumpWidget(_wrap(const TopUpPage(), provider: provider));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });
}
