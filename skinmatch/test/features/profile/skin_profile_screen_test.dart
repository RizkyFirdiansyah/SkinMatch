import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/core/routing/app_router.dart';
import 'package:skinmatch/features/profile/presentation/skin_profile_screen.dart';

void main() {
  testWidgets('initial setup collects demographics before the questionnaire', (
    tester,
  ) async {
    final apiClient = _ProfileSetupApiClient();
    final router = GoRouter(
      initialLocation: AppRoutes.profileSetup,
      routes: [
        GoRoute(
          path: AppRoutes.profileSetup,
          builder: (_, _) => const SkinProfileScreen(),
        ),
        GoRoute(
          path: AppRoutes.profileSetupQuestionnaire,
          builder: (_, state) {
            final details = state.extra as Map<String, String>;
            return Scaffold(
              body: Text(
                '${details['name']} · ${details['age_range']} · '
                '${details['biological_sex']}',
              ),
            );
          },
        ),
      ],
    );
    addTearDown(apiClient.close);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tipe Kulit Biologis'), findsNothing);
    await tester.tap(find.text('18-24'));
    await tester.tap(find.text('Pria'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut ke Kuesioner'));
    await tester.pumpAndSettle();

    expect(find.text('Nadia Putri · 18-24 · male'), findsOneWidget);
  });
}

class _ProfileSetupApiClient extends ApiClient {
  @override
  Future<Map<String, dynamic>> getProfile() async => {
    'user_id': 1,
    'name': 'Nadia Putri',
  };
}
