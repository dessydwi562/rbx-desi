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
        builder: (_, state) =>
            ProductDetailPage(slug: state.pathParameters['slug']!),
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
      expect(
        find.text('Professional UI framework for Roblox games'),
        findsOneWidget,
      );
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

      await tester.ensureVisible(find.text('Top Up Balance'));
      await tester.tap(find.text('Top Up Balance'));
      await tester.pumpAndSettle();

      expect(find.text('Top Up Route'), findsOneWidget);
    });

    testWidgets('buy personal shows success popup', (tester) async {
      await tester.pumpWidget(_wrap('ui-system-pro'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Buy Personal'));
      await tester.tap(find.text('Buy Personal'));
      await tester.pumpAndSettle();

      expect(
        find.text('You have successfully bought UI System Pro.'),
        findsOneWidget,
      );
      expect(find.text('OK'), findsOneWidget);
    });
  });
}
