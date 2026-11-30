import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/features/profile/presentation/profile_screen.dart';

void main() {
  testWidgets('logout asks for confirmation and cancel keeps the session', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileOverviewProvider.overrideWith(
            (ref) async => {
              'name': 'Test User',
              'user_id': 1,
              'skin_type': 'Normal',
            },
          ),
          scanHistoryProvider.overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Keluar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi keluar'), findsOneWidget);
    expect(
      find.text('Apakah Anda yakin ingin keluar dari akun ini?'),
      findsOneWidget,
    );

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi keluar'), findsNothing);
    expect(find.text('Keluar'), findsOneWidget);
  });
}
