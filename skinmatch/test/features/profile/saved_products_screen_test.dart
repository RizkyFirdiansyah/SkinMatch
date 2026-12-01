import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/core/routing/app_router.dart';
import 'package:skinmatch/features/profile/presentation/profile_screen.dart';
import 'package:skinmatch/features/profile/presentation/saved_products_screen.dart';
import 'package:skinmatch/shared/models/saved_product_models.dart';

void main() {
  testWidgets('profile opens saved products and a product opens its analysis', (
    tester,
  ) async {
    final apiClient = _SavedProductsApiClient();
    final router = GoRouter(
      initialLocation: AppRoutes.profile,
      routes: [
        GoRoute(
          path: AppRoutes.profile,
          builder: (_, _) => const ProfileScreen(),
        ),
        GoRoute(
          path: AppRoutes.savedProducts,
          builder: (_, _) => const SavedProductsScreen(),
        ),
        GoRoute(
          path: AppRoutes.analysis,
          builder: (_, state) =>
              Scaffold(body: Text('Analysis ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          profileOverviewProvider.overrideWith(
            (ref) async => {
              'user_id': 1,
              'name': 'Raihan Daffa',
              'age_range': '18-24',
              'biological_sex': 'male',
              'skin_type': 'kering',
            },
          ),
          scanHistoryProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.text('Disimpan'));
    await tester.pumpAndSettle();

    expect(find.text('Daily Moisturizer'), findsOneWidget);
    await tester.tap(find.text('Daily Moisturizer'));
    await tester.pumpAndSettle();

    expect(find.text('Analysis 42'), findsOneWidget);
  });
}

class _SavedProductsApiClient extends ApiClient {
  @override
  Future<List<SavedProductItem>> getSavedProducts() async => const [
    SavedProductItem(
      scanId: '42',
      productName: 'Daily Moisturizer',
      brand: 'Brand A',
      result: 'cocok',
    ),
  ];
}
