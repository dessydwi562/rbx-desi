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
