import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/core/routing/app_router.dart';
import 'package:skinmatch/features/profile/presentation/profile_details_screen.dart';
import 'package:skinmatch/features/profile/presentation/profile_screen.dart';

void main() {
  const profile = {
    'user_id': 42,
    'name': 'Nadia Putri',
    'age_range': '18-24',
    'biological_sex': 'FEMALE',
    'skin_type': 'Kering',
  };

  testWidgets('profile identity opens read-only profile details', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: AppRoutes.profile,
      routes: [
        GoRoute(
          path: AppRoutes.profile,
          builder: (_, _) => const ProfileScreen(),
        ),
        GoRoute(
          path: AppRoutes.profileDetails,
          builder: (_, _) => const ProfileDetailsScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileOverviewProvider.overrideWith((ref) async => profile),
          profileDetailsProvider.overrideWith((ref) async => profile),
          scanHistoryProvider.overrideWith((ref) async => const []),
          savedProductsProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Umur dan jenis kelamin hanya diisi saat setup awal. '
        'Untuk memperbarui tipe kulit, ulangi kuesioner.',
      ),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('profile-identity-details')));
    await tester.pumpAndSettle();

    expect(find.text('Demografi Klinis'), findsOneWidget);
    expect(find.text('Nadia Putri'), findsOneWidget);
    expect(find.text('#SKIN-42'), findsOneWidget);
    expect(find.text('18-24 th'), findsOneWidget);
    expect(find.text('Wanita'), findsOneWidget);
    expect(find.text('Kering'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Ulangi Kuesioner'), findsNothing);
  });
}
