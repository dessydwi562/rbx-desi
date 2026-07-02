# Fake Top Up and Product Detail Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the Top Up backend payment flow with a polished local QRIS simulation that updates in-memory balance, and add a product detail page for featured products.

**Architecture:** Keep auth/profile/license backend behavior unchanged. Move dummy products into shared data, add an authenticated `/products/:slug` route, and update `AuthProvider`/`User` so fake top-up can credit the current in-memory user and notify all pages.

**Tech Stack:** Flutter, Dart 3.11.4, Provider, GoRouter, Dio, flutter_test, package:flutter_lints.

## Global Constraints

- Backend remains active for auth, profile, user refresh, and licenses.
- Only Top Up payment flow becomes local/fake.
- Top Up UI must not display a `Demo payment` label.
- Fake balance is session-only and may reset after app restart or backend `refreshUser()`.
- Match existing violet/fuchsia glassmorphism style through `AppTheme`, `PanelCard`, and `GradientButton`.
- Do not add new package dependencies.
- Follow existing service/provider patterns; do not introduce a service locator.

---

## File Structure

- Modify `lib/models/user.dart`: add `User.copyWith` so providers can update immutable user values.
- Modify `lib/providers/auth_provider.dart`: add `applyFakeTopUp(int amount)` and keep existing backend refresh behavior unchanged.
- Create `lib/data/dummy_products.dart`: shared dummy products currently embedded in dashboard.
- Modify `lib/pages/dashboard_page.dart`: import shared dummy products and navigate product cards to detail route.
- Create `lib/pages/product_detail_page.dart`: authenticated product detail UI backed by shared dummy data.
- Modify `lib/router/app_router.dart`: add `/products/:slug` inside the existing `ShellRoute`.
- Modify `lib/pages/topup_page.dart`: remove backend create/poll behavior, generate local QR order, add `Saya sudah bayar` action, and render a local QR-like visual.
- Modify tests:
  - `test/models/user_test.dart`
  - `test/providers/auth_provider_test.dart`
  - `test/pages/topup_page_test.dart`
  - `test/pages/dashboard_page_test.dart`
  - Create `test/pages/product_detail_page_test.dart`

---

### Task 1: Add immutable user copying and fake top-up provider method

**Files:**
- Modify: `lib/models/user.dart`
- Modify: `lib/providers/auth_provider.dart`
- Test: `test/models/user_test.dart`
- Test: `test/providers/auth_provider_test.dart`

**Interfaces:**
- Produces: `User copyWith({String? id, String? publicId, String? email, String? username, String? fullName, String? displayName, String? avatarUrl, String? lastLoginAt, String? lastLoginProvider, String? role, int? walletBalance, int? totalTopUp, int? totalSpent, String? robloxUserId, FreeAudio? freeAudio, List<String>? providers})`
- Produces: `void AuthProvider.applyFakeTopUp(int amount)`
- Consumes: existing `AuthProvider.user` getter and `User` fields.

- [ ] **Step 1: Add failing `User.copyWith` tests**

Append these tests inside the existing `main()` in `test/models/user_test.dart`:

```dart
group('User.copyWith', () {
  test('overrides wallet and total top up while preserving other fields', () {
    final user = User.fromJson({
      'id': 'user-1',
      'publicId': 'ACC-1',
      'email': 'test@example.com',
      'displayName': 'Test User',
      'role': 'USER',
      'walletBalance': 50000,
      'totalTopUp': 100000,
      'totalSpent': 25000,
      'robloxUserId': '123456789',
      'freeAudio': {
        'dateKey': '2026-06-19',
        'usedToday': 1,
        'dailyLimit': 3,
        'paidAudioCost': 2000,
      },
      'providers': ['DISCORD'],
    });

    final updated = user.copyWith(
      walletBalance: 75000,
      totalTopUp: 125000,
    );

    expect(updated.id, 'user-1');
    expect(updated.publicId, 'ACC-1');
    expect(updated.email, 'test@example.com');
    expect(updated.displayName, 'Test User');
    expect(updated.walletBalance, 75000);
    expect(updated.totalTopUp, 125000);
    expect(updated.totalSpent, 25000);
    expect(updated.robloxUserId, '123456789');
    expect(updated.freeAudio?.usedToday, 1);
    expect(updated.providers, ['DISCORD']);
  });
});
```

- [ ] **Step 2: Run the model test to verify it fails**

Run:

```bash
flutter test test/models/user_test.dart --plain-name 'overrides wallet and total top up while preserving other fields'
```

Expected: FAIL with a compile error like `The method 'copyWith' isn't defined for the type 'User'`.

- [ ] **Step 3: Implement `User.copyWith`**

In `lib/models/user.dart`, add this method inside `class User`, after the constructor and before `factory User.fromJson`:

```dart
  User copyWith({
    String? id,
    String? publicId,
    String? email,
    String? username,
    String? fullName,
    String? displayName,
    String? avatarUrl,
    String? lastLoginAt,
    String? lastLoginProvider,
    String? role,
    int? walletBalance,
    int? totalTopUp,
    int? totalSpent,
    String? robloxUserId,
    FreeAudio? freeAudio,
    List<String>? providers,
  }) {
    return User(
      id: id ?? this.id,
      publicId: publicId ?? this.publicId,
      email: email ?? this.email,
      username: username ?? this.username,
      fullName: fullName ?? this.fullName,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      lastLoginProvider: lastLoginProvider ?? this.lastLoginProvider,
      role: role ?? this.role,
      walletBalance: walletBalance ?? this.walletBalance,
      totalTopUp: totalTopUp ?? this.totalTopUp,
      totalSpent: totalSpent ?? this.totalSpent,
      robloxUserId: robloxUserId ?? this.robloxUserId,
      freeAudio: freeAudio ?? this.freeAudio,
      providers: providers ?? this.providers,
    );
  }
```

- [ ] **Step 4: Run the model test to verify it passes**

Run:

```bash
flutter test test/models/user_test.dart --plain-name 'overrides wallet and total top up while preserving other fields'
```

Expected: PASS.

- [ ] **Step 5: Add failing `AuthProvider.applyFakeTopUp` tests**

Append these tests inside `group('AuthProvider', () { ... })` in `test/providers/auth_provider_test.dart`:

```dart
    test('applyFakeTopUp increases wallet and total top up and notifies listeners', () async {
      final provider = buildProvider();
      provider.debugSetUserForTest(User.fromJson({
        'id': 'user-1',
        'email': 'test@example.com',
        'displayName': 'Test User',
        'role': 'USER',
        'walletBalance': 50000,
        'totalTopUp': 100000,
        'totalSpent': 25000,
        'providers': ['DISCORD'],
      }));
      int notifyCount = 0;
      provider.addListener(() => notifyCount++);

      provider.applyFakeTopUp(25000);

      expect(provider.user?.walletBalance, 75000);
      expect(provider.user?.totalTopUp, 125000);
      expect(provider.user?.totalSpent, 25000);
      expect(notifyCount, 1);
    });

    test('applyFakeTopUp does nothing when no user is authenticated', () {
      final provider = buildProvider();
      int notifyCount = 0;
      provider.addListener(() => notifyCount++);

      provider.applyFakeTopUp(25000);

      expect(provider.user, isNull);
      expect(notifyCount, 0);
    });
```

Also add this temporary test helper extension at the bottom of `test/providers/auth_provider_test.dart`, after `main()`:

```dart
extension _AuthProviderTestHelpers on AuthProvider {
  void debugSetUserForTest(User user) {
    // This extension intentionally fails until AuthProvider exposes a real
    // test-only setter in the next implementation step.
    throw UnimplementedError();
  }
}
```

- [ ] **Step 6: Run provider fake top-up test to verify it fails**

Run:

```bash
flutter test test/providers/auth_provider_test.dart --plain-name 'applyFakeTopUp increases wallet and total top up and notifies listeners'
```

Expected: FAIL because `debugSetUserForTest` throws, and then after that is removed, `applyFakeTopUp` is not defined.

- [ ] **Step 7: Implement provider method and replace test helper**

In `lib/providers/auth_provider.dart`, add this method inside `class AuthProvider`, after `refreshUser()` and before `logout()`:

```dart
  void applyFakeTopUp(int amount) {
    final current = _user;
    if (current == null) return;

    _user = current.copyWith(
      walletBalance: current.walletBalance + amount,
      totalTopUp: current.totalTopUp + amount,
    );
    notifyListeners();
  }
```

For the tests, remove the `_AuthProviderTestHelpers` extension and replace the test setup in `test/providers/auth_provider_test.dart` with a real canned `/auth/me` response. Add these imports at the top:

```dart
import 'dart:convert';
import 'dart:typed_data';
```

Add this adapter class near `_StubWebAuth`:

```dart
class _UserAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode({
        'user': {
          'id': 'user-1',
          'email': 'test@example.com',
          'displayName': 'Test User',
          'role': 'USER',
          'walletBalance': 50000,
          'totalTopUp': 100000,
          'totalSpent': 25000,
          'providers': ['DISCORD'],
        },
      })),
      200,
      headers: {Headers.contentTypeHeader: ['application/json']},
    );
  }

  @override
  void close({bool force = false}) {}
}
```

Add this helper inside `main()` near `buildProvider()`:

```dart
  Future<AuthProvider> buildProviderWithUser() async {
    final storage = AuthStorage(storage: const FlutterSecureStorage());
    final dio = Dio()..httpClientAdapter = _UserAdapter();
    final auth = AuthService(
      storage: storage,
      dio: dio,
      webAuthenticator: _StubWebAuth(),
    );
    final user = UserService(dio: dio);
    final provider = AuthProvider(authService: auth, userService: user);
    await provider.loginWithGoogle();
    return provider;
  }
```

Change the first fake top-up test setup to:

```dart
      final provider = await buildProviderWithUser();
```

Keep the unauthenticated test using `buildProvider()`.

- [ ] **Step 8: Run provider tests**

Run:

```bash
flutter test test/providers/auth_provider_test.dart
```

Expected: PASS.

- [ ] **Step 9: Commit Task 1**

Run:

```bash
git add lib/models/user.dart lib/providers/auth_provider.dart test/models/user_test.dart test/providers/auth_provider_test.dart
git commit -m "feat(auth): support fake topup balance updates" -m "Co-Authored-By: Claude <noreply@anthropic.com>"
```

Expected: commit succeeds.

---

### Task 2: Share dummy product data and add product detail route/page

**Files:**
- Create: `lib/data/dummy_products.dart`
- Create: `lib/pages/product_detail_page.dart`
- Modify: `lib/pages/dashboard_page.dart`
- Modify: `lib/router/app_router.dart`
- Test: `test/pages/product_detail_page_test.dart`
- Test: `test/pages/dashboard_page_test.dart`

**Interfaces:**
- Produces: `final List<Product> dummyProducts`
- Produces: `Product? findDummyProductBySlug(String slug)`
- Produces: `class ProductDetailPage extends StatelessWidget { const ProductDetailPage({super.key, required this.slug}); final String slug; }`
- Consumes: `ProductCard(product: product, onTap: ...)`, `context.go('/products/${product.slug}')`, existing `PanelCard`, `GradientButton`, and `AppTheme`.

- [ ] **Step 1: Write product detail widget tests**

Create `test/pages/product_detail_page_test.dart` with this content:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rbx_mobile_apps/pages/product_detail_page.dart';

Widget _wrap(String slug) {
  final router = GoRouter(
    initialLocation: '/products/$slug',
    routes: [
      GoRoute(
        path: '/dashboard',
        builder: (_, __) => const Scaffold(body: Text('Dashboard')),
      ),
      GoRoute(
        path: '/topup',
        builder: (_, __) => const Scaffold(body: Text('Top Up Route')),
      ),
      GoRoute(
        path: '/products/:slug',
        builder: (_, state) => ProductDetailPage(
          slug: state.pathParameters['slug']!,
        ),
      ),
    ],
  );

  return MaterialApp.router(routerConfig: router);
}

void main() {
  group('ProductDetailPage', () {
    testWidgets('renders product information for valid slug', (tester) async {
      await tester.pumpWidget(_wrap('ui-system-pro'));
      await tester.pumpAndSettle();

      expect(find.text('UI System Pro'), findsWidgets);
      expect(find.text('Professional UI framework for Roblox games'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Commercial'), findsOneWidget);
      expect(find.text('Enterprise'), findsOneWidget);
      expect(find.text('Buy Personal'), findsOneWidget);
      expect(find.text('Top Up Balance'), findsOneWidget);
    });

    testWidgets('renders not found UI for invalid slug', (tester) async {
      await tester.pumpWidget(_wrap('missing-product'));
      await tester.pumpAndSettle();

      expect(find.text('Product not found'), findsOneWidget);
      expect(find.text('Back to Dashboard'), findsOneWidget);
    });

    testWidgets('top up action navigates to topup route', (tester) async {
      await tester.pumpWidget(_wrap('ui-system-pro'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Top Up Balance'));
      await tester.pumpAndSettle();

      expect(find.text('Top Up Route'), findsOneWidget);
    });
  });
}
```

- [ ] **Step 2: Run product detail tests to verify they fail**

Run:

```bash
flutter test test/pages/product_detail_page_test.dart
```

Expected: FAIL because `lib/pages/product_detail_page.dart` does not exist.

- [ ] **Step 3: Create shared dummy product data**

Create `lib/data/dummy_products.dart`:

```dart
import '../models/product.dart';

/// Dummy products shaped exactly like the future `GET /products` response.
/// Keep this JSON-shaped so `Product.fromJson` stays the migration boundary.
final List<Product> dummyProducts = <Map<String, dynamic>>[
  {
    'id': 'clx4prod1',
    'name': 'UI System Pro',
    'slug': 'ui-system-pro',
    'shortDesc': 'Professional UI framework for Roblox games',
    'thumbnail': '/images/ui-system-pro.png',
    'pricePersonal': 50000,
    'priceCommercial': 150000,
    'priceEnterprise': 500000,
    'featured': true,
    'version': '1.2.0',
    'tags': ['ui', 'framework', 'professional'],
    'category': {'id': 'clx4cat1', 'name': 'UI Systems', 'slug': 'ui-systems'},
    'image': '/images/ui-system-pro.png',
    'soldCount': 42,
    'createdAt': '2026-05-01T10:00:00.000Z',
  },
  {
    'id': 'clx4prod2',
    'name': 'Anti-Cheat Kit',
    'slug': 'anti-cheat-kit',
    'shortDesc': 'Server-side exploit detection and mitigation',
    'thumbnail': '/images/anti-cheat.png',
    'pricePersonal': 75000,
    'priceCommercial': 200000,
    'priceEnterprise': 600000,
    'featured': false,
    'version': '2.0.1',
    'tags': ['security', 'anti-cheat'],
    'category': {
      'id': 'clx4cat2',
      'name': 'Utility Scripts',
      'slug': 'utility-scripts',
    },
    'image': '/images/anti-cheat.png',
    'soldCount': 128,
    'createdAt': '2026-04-20T10:00:00.000Z',
  },
  {
    'id': 'clx4prod3',
    'name': 'DataStore Manager',
    'slug': 'datastore-manager',
    'shortDesc': 'Reliable save system with caching and retries',
    'thumbnail': '/images/datastore.png',
    'pricePersonal': 35000,
    'priceCommercial': 100000,
    'priceEnterprise': 350000,
    'featured': true,
    'version': '3.4.0',
    'tags': ['data', 'utility'],
    'category': {
      'id': 'clx4cat2',
      'name': 'Utility Scripts',
      'slug': 'utility-scripts',
    },
    'image': '/images/datastore.png',
    'soldCount': 87,
    'createdAt': '2026-05-10T10:00:00.000Z',
  },
].map(Product.fromJson).toList();

Product? findDummyProductBySlug(String slug) {
  for (final product in dummyProducts) {
    if (product.slug == slug) return product;
  }
  return null;
}
```

- [ ] **Step 4: Create product detail page**

Create `lib/pages/product_detail_page.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../data/dummy_products.dart';
import '../models/product.dart';
import '../widgets/gradient_button.dart';
import '../widgets/panel_card.dart';

final _rupiahFormat = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

class ProductDetailPage extends StatelessWidget {
  const ProductDetailPage({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context) {
    final product = findDummyProductBySlug(slug);
    if (product == null) return const _ProductNotFound();

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('PRODUCT', style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 8),
            Text(product.name, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              product.shortDesc ?? 'Roblox product for your experience.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            _HeroPanel(product: product),
            const SizedBox(height: 16),
            _OverviewPanel(product: product),
            const SizedBox(height: 16),
            _PricingPanel(product: product),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GradientButton(
                    text: 'Buy Personal',
                    onPressed: () => context.go('/topup'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.go('/topup'),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.white.withOpacity(0.14)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(50),
                      ),
                    ),
                    child: const Text(
                      'Top Up Balance',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.panelBorder),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.violet.withOpacity(0.35),
            AppTheme.fuchsia.withOpacity(0.22),
            AppTheme.panelBg,
          ],
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: Icon(
              Icons.widgets_rounded,
              size: 82,
              color: Colors.white.withOpacity(0.28),
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: _Pill(text: product.category?.name ?? 'Product'),
          ),
          if (product.featured)
            const Positioned(
              top: 16,
              right: 16,
              child: _GradientPill(text: 'FEATURED'),
            ),
        ],
      ),
    );
  }
}

class _OverviewPanel extends StatelessWidget {
  const _OverviewPanel({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Overview',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _Metric(label: 'Version', value: product.version ?? '-')),
              Expanded(child: _Metric(label: 'Sold', value: '${product.soldCount}')),
            ],
          ),
          if (product.tags.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: product.tags.map((tag) => _Pill(text: tag)).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _PricingPanel extends StatelessWidget {
  const _PricingPanel({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'License Pricing',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          _PriceRow(label: 'Personal', price: product.pricePersonal),
          const SizedBox(height: 10),
          _PriceRow(label: 'Commercial', price: product.priceCommercial),
          const SizedBox(height: 10),
          _PriceRow(label: 'Enterprise', price: product.priceEnterprise),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.label, required this.price});

  final String label;
  final int price;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          Text(
            _rupiahFormat.format(price),
            style: const TextStyle(color: AppTheme.violet, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: AppTheme.textTertiary, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Text(
        text,
        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _GradientPill extends StatelessWidget {
  const _GradientPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ProductNotFound extends StatelessWidget {
  const _ProductNotFound();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: PanelCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppTheme.rose.withOpacity(0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.search_off_rounded, color: AppTheme.rose, size: 32),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Product not found',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'The product you are looking for is not available.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
                ),
                const SizedBox(height: 20),
                GradientButton(
                  text: 'Back to Dashboard',
                  onPressed: () => context.go('/dashboard'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: Update dashboard to use shared dummy data and product navigation**

In `lib/pages/dashboard_page.dart`:

1. Add import:

```dart
import '../data/dummy_products.dart';
```

2. Remove the local `_dummyProducts` declaration entirely.

3. Replace the featured products list usage:

```dart
                itemCount: dummyProducts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final product = dummyProducts[i];
                  return ProductCard(
                    product: product,
                    onTap: () => context.go('/products/${product.slug}'),
                  );
                },
```

- [ ] **Step 6: Add router import and route**

In `lib/router/app_router.dart`, add import:

```dart
import '../pages/product_detail_page.dart';
```

Inside the existing `ShellRoute.routes` list, between dashboard and topup routes, add:

```dart
          GoRoute(
            path: '/products/:slug',
            builder: (context, state) => ProductDetailPage(
              slug: state.pathParameters['slug']!,
            ),
          ),
```

- [ ] **Step 7: Add dashboard navigation test**

In `test/pages/dashboard_page_test.dart`, add import:

```dart
import 'package:go_router/go_router.dart';
import 'package:rbx_mobile_apps/pages/product_detail_page.dart';
```

Add this router wrapper helper below `_wrap`:

```dart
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
        builder: (_, state) => ProductDetailPage(
          slug: state.pathParameters['slug']!,
        ),
      ),
    ],
  );

  return MaterialApp.router(routerConfig: router);
}
```

Add this test inside `group('DashboardPage', () { ... })`:

```dart
    testWidgets('tapping featured product opens product detail', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrapWithRouter(provider: provider));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.tap(find.text('UI System Pro'));
      await tester.pumpAndSettle();

      expect(find.text('License Pricing'), findsOneWidget);
      expect(find.text('Buy Personal'), findsOneWidget);
    });
```

- [ ] **Step 8: Run product detail and dashboard tests**

Run:

```bash
flutter test test/pages/product_detail_page_test.dart test/pages/dashboard_page_test.dart
```

Expected: PASS. If dashboard existing tests fail because they expect Indonesian copy that no longer exists, update those expectations to the current English copy already rendered by `DashboardPage`:

```dart
expect(find.text('Hello, Test User!'), findsOneWidget);
expect(find.text('Welcome back to RBX Royale.'), findsOneWidget);
expect(find.text('Free audio today'), findsOneWidget);
```

- [ ] **Step 9: Commit Task 2**

Run:

```bash
git add lib/data/dummy_products.dart lib/pages/product_detail_page.dart lib/pages/dashboard_page.dart lib/router/app_router.dart test/pages/product_detail_page_test.dart test/pages/dashboard_page_test.dart
git commit -m "feat(products): add product detail page" -m "Co-Authored-By: Claude <noreply@anthropic.com>"
```

Expected: commit succeeds.

---

### Task 3: Replace Top Up backend flow with local QRIS simulation

**Files:**
- Modify: `lib/pages/topup_page.dart`
- Test: `test/pages/topup_page_test.dart`

**Interfaces:**
- Consumes: `AuthProvider.applyFakeTopUp(int amount)` from Task 1.
- Produces: local top-up states using existing `TopUpStep` values: `input`, `processing`, `qris`, `success`, `failed`, `timeout`.
- Produces: `Saya sudah bayar` button in QRIS step.

- [ ] **Step 1: Update Top Up tests for fake QR flow**

In `test/pages/topup_page_test.dart`, update `FakeAuthProvider` to implement the new interface. Add after `refreshUser()`:

```dart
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
```

Update existing copy expectations to match current English UI if needed:

```dart
expect(find.text('Top up via QRIS'), findsOneWidget);
expect(find.text('Top-up amount'), findsOneWidget);
expect(find.text('Quick amounts'), findsOneWidget);
expect(find.text('Continue to QRIS'), findsOneWidget);
expect(find.text('Minimum top up is Rp 1,000.'), findsOneWidget);
expect(find.text('Maximum QRIS amount is Rp 500,000.'), findsOneWidget);
```

Add this test inside `group('TopUpPage', () { ... })`:

```dart
    testWidgets('fake QR flow credits balance after user confirms payment', (tester) async {
      final provider = FakeAuthProvider(user: _createTestUser());

      await tester.pumpWidget(_wrap(const TopUpPage(), provider: provider));

      await tester.enterText(find.byType(TextField), '25000');
      await tester.tap(find.text('Continue to QRIS'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Scan QR Code'), findsOneWidget);
      expect(find.text('Awaiting payment'), findsOneWidget);
      expect(find.text('Saya sudah bayar'), findsOneWidget);

      await tester.tap(find.text('Saya sudah bayar'));
      await tester.pump();

      expect(find.text('Top Up Successful!'), findsOneWidget);
      expect(provider.user?.walletBalance, 75000);
      expect(provider.user?.totalTopUp, 125000);
      expect(find.textContaining('75.000'), findsWidgets);
    });
```

- [ ] **Step 2: Run Top Up tests to verify fake flow fails**

Run:

```bash
flutter test test/pages/topup_page_test.dart --plain-name 'fake QR flow credits balance after user confirms payment'
```

Expected: FAIL because `Saya sudah bayar` does not exist and current code calls backend payment creation.

- [ ] **Step 3: Remove backend service dependency and polling state**

In `lib/pages/topup_page.dart`:

1. Remove import:

```dart
import '../services/topup_service.dart';
```

2. Remove this field:

```dart
  late final TopUpService _topUpService = context.read<TopUpService>();
```

3. Remove polling fields:

```dart
  Timer? _pollingTimer;
  DateTime? _pollingStart;
  static const _pollingInterval = Duration(seconds: 3);
  static const _pollingTimeout = Duration(minutes: 5);
```

4. Remove `_pollingTimer?.cancel();` from `dispose()` and `_handleReset()`.

5. Delete the entire `_startPolling(String reference)` method.

- [ ] **Step 4: Add local order generation and fake payment confirmation**

In `lib/pages/topup_page.dart`, replace `_handleSubmit()` with:

```dart
  Future<void> _handleSubmit() async {
    setState(() => _error = null);

    final amount = int.tryParse(_amountController.text);
    if (amount == null || amount < 1000) {
      setState(() => _error = 'Minimum top up is Rp 1,000.');
      return;
    }
    if (amount > 500000) {
      setState(() => _error = 'Maximum QRIS amount is Rp 500,000.');
      return;
    }

    setState(() => _step = TopUpStep.processing);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;

    final now = DateTime.now();
    setState(() {
      _orderId = 'QRIS-${now.millisecondsSinceEpoch}';
      _qrisImageUrl = null;
      _orderAmount = amount;
      _expiresAt = now.add(const Duration(minutes: 5)).toIso8601String();
      _step = TopUpStep.qris;
    });
    _startCountdown();
  }
```

Add this method below `_handleSubmit()`:

```dart
  void _handlePaid() {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user == null) {
      setState(() {
        _step = TopUpStep.input;
        _error = 'Please log in again before topping up.';
      });
      return;
    }

    _countdownTimer?.cancel();
    authProvider.applyFakeTopUp(_orderAmount);
    setState(() => _step = TopUpStep.success);
  }
```

- [ ] **Step 5: Replace network QR image with local QR-like visual**

In `_buildQrisStep()`, replace the `if (_qrisImageUrl != null) Container(... Image.network ...)` block with:

```dart
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: _FakeQrCode(seed: _orderId ?? 'QRIS'),
              ),
```

Replace the polling indicator `Container` block with this payment instruction and button:

```dart
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.violet.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.violet.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.qr_code_scanner_rounded, color: AppTheme.violet.withOpacity(0.8), size: 20),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Complete the payment in your e-wallet or mobile banking app.',
                        style: TextStyle(color: AppTheme.violet, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GradientButton(
                text: 'Saya sudah bayar',
                onPressed: _handlePaid,
              ),
              const SizedBox(height: 12),
```

Keep the existing `Cancel & Go Back` outlined button after this.

Also add order id to the payment details column after amount:

```dart
                    const SizedBox(height: 12),
                    _DetailRow(label: 'Order ID', value: _orderId ?? '-'),
```

- [ ] **Step 6: Add `_FakeQrCode` widget**

At the bottom of `lib/pages/topup_page.dart`, before `_DetailRow`, add:

```dart
class _FakeQrCode extends StatelessWidget {
  const _FakeQrCode({required this.seed});

  final String seed;

  bool _filled(int row, int col) {
    final value = seed.codeUnits.fold<int>(0, (sum, code) => sum + code);
    return (row * 17 + col * 31 + value) % 5 < 2;
  }

  bool _finder(int row, int col, int startRow, int startCol) {
    final r = row - startRow;
    final c = col - startCol;
    if (r < 0 || c < 0 || r > 6 || c > 6) return false;
    final border = r == 0 || c == 0 || r == 6 || c == 6;
    final center = r >= 2 && r <= 4 && c >= 2 && c <= 4;
    return border || center;
  }

  @override
  Widget build(BuildContext context) {
    const size = 21;
    return SizedBox(
      width: 220,
      height: 220,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: size,
        ),
        itemCount: size * size,
        itemBuilder: (_, index) {
          final row = index ~/ size;
          final col = index % size;
          final finder = _finder(row, col, 0, 0) ||
              _finder(row, col, 0, size - 7) ||
              _finder(row, col, size - 7, 0);
          final filled = finder || _filled(row, col);
          return Container(
            margin: const EdgeInsets.all(1),
            decoration: BoxDecoration(
              color: filled ? Colors.black : Colors.white,
              borderRadius: BorderRadius.circular(finder ? 1 : 2),
            ),
          );
        },
      ),
    );
  }
}
```

- [ ] **Step 7: Run Top Up tests**

Run:

```bash
flutter test test/pages/topup_page_test.dart
```

Expected: PASS.

- [ ] **Step 8: Commit Task 3**

Run:

```bash
git add lib/pages/topup_page.dart test/pages/topup_page_test.dart
git commit -m "feat(topup): simulate qris payments locally" -m "Co-Authored-By: Claude <noreply@anthropic.com>"
```

Expected: commit succeeds.

---

### Task 4: Final analysis and full test pass

**Files:**
- Modify only if tests or analyzer expose issues in files changed by Tasks 1-3.

**Interfaces:**
- Consumes all previous task outputs.
- Produces a clean analyzed/tested implementation.

- [ ] **Step 1: Run formatter**

Run:

```bash
dart format lib/models/user.dart lib/providers/auth_provider.dart lib/data/dummy_products.dart lib/pages/product_detail_page.dart lib/pages/dashboard_page.dart lib/router/app_router.dart lib/pages/topup_page.dart test/models/user_test.dart test/providers/auth_provider_test.dart test/pages/product_detail_page_test.dart test/pages/dashboard_page_test.dart test/pages/topup_page_test.dart
```

Expected: command completes and reports formatted files or `Changed 0 files`.

- [ ] **Step 2: Run analyzer**

Run:

```bash
flutter analyze
```

Expected: no errors. If warnings appear from changed files, fix them before continuing.

- [ ] **Step 3: Run focused tests**

Run:

```bash
flutter test test/models/user_test.dart test/providers/auth_provider_test.dart test/pages/product_detail_page_test.dart test/pages/dashboard_page_test.dart test/pages/topup_page_test.dart
```

Expected: PASS.

- [ ] **Step 4: Run full test suite**

Run:

```bash
flutter test
```

Expected: PASS. If unrelated pre-existing tests fail, capture the exact failure and confirm whether it is unrelated before modifying anything outside this feature scope.

- [ ] **Step 5: Inspect git diff**

Run:

```bash
git diff --stat HEAD
```

Expected: only files from this plan are changed. The repository already has unrelated uncommitted app/icon/generated-file changes; do not stage or modify those unless explicitly instructed.

- [ ] **Step 6: Commit final fixes if needed**

If formatting/analyzer/test fixes changed files after Task 3, run:

```bash
git add lib/models/user.dart lib/providers/auth_provider.dart lib/data/dummy_products.dart lib/pages/product_detail_page.dart lib/pages/dashboard_page.dart lib/router/app_router.dart lib/pages/topup_page.dart test/models/user_test.dart test/providers/auth_provider_test.dart test/pages/product_detail_page_test.dart test/pages/dashboard_page_test.dart test/pages/topup_page_test.dart
git commit -m "chore: polish fake topup product detail tests" -m "Co-Authored-By: Claude <noreply@anthropic.com>"
```

Expected: commit succeeds, or skip this step if there are no changes to commit.

---

## Self-Review

- Spec coverage: covered fake local Top Up, no demo label, in-memory balance update through `AuthProvider`, shared dummy products, `/products/:slug`, product detail found/not-found UI, and relevant tests.
- Placeholder scan: no `TBD`, `TODO`, or vague implementation-only steps remain.
- Type consistency: `User.copyWith`, `AuthProvider.applyFakeTopUp`, `dummyProducts`, `findDummyProductBySlug`, and `ProductDetailPage(slug: ...)` are consistently named across tasks.
