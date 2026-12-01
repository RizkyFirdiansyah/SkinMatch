import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/core/routing/app_router.dart';
import 'package:skinmatch/features/profile/presentation/skin_profile_screen.dart';

void main() {
  test('profile update request includes the trimmed name', () async {
    FlutterSecureStorage.setMockInitialValues({
      'skinmatch_access_token': 'test-token',
    });
    final requests = <http.Request>[];
    final apiClient = ApiClient(
      client: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({'status': 'success', 'data': <String, dynamic>{}}),
          200,
        );
      }),
      storage: const FlutterSecureStorage(),
      baseUrl: 'http://localhost:8000',
    );
    addTearDown(apiClient.close);

    await apiClient.updateProfile(
      name: '  Nadia Putri  ',
      skinType: 'Kering',
      ageRange: '18-24',
      biologicalSex: 'FEMALE',
    );

    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/api/profile');
    expect(requests.single.method, 'PUT');
    expect(jsonDecode(requests.single.body), {
      'name': 'Nadia Putri',
      'skin_type': 'Kering',
      'age_range': '18-24',
      'biological_sex': 'FEMALE',
    });
  });

  testWidgets('name can be edited and is saved with the skin profile', (
    tester,
  ) async {
    final apiClient = _ProfileApiClient();
    final router = GoRouter(
      initialLocation: AppRoutes.editProfile,
      routes: [
        GoRoute(
          path: AppRoutes.editProfile,
          builder: (_, _) => const SkinProfileScreen(),
        ),
        GoRoute(
          path: AppRoutes.profile,
          builder: (_, _) => const Scaffold(body: Text('Profile home')),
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

    final nameField = find.byKey(const Key('profile-name-field'));
    expect(tester.widget<TextField>(nameField).readOnly, isFalse);
    await tester.enterText(nameField, '  Nadia Putri  ');
    await tester.pumpAndSettle();
    expect(find.text('Nadia Putri'), findsOneWidget);

    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();

    expect(apiClient.savedName, 'Nadia Putri');
    expect(find.text('Profile home'), findsOneWidget);
  });
}

class _ProfileApiClient extends ApiClient {
  String? savedName;

  @override
  Future<Map<String, dynamic>> getProfile() async => {
    'user_id': 1,
    'name': 'Raihan Daffa',
    'age_range': '18-24',
    'biological_sex': 'MALE',
    'skin_type': 'Kering',
  };

  @override
  Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String skinType,
    required String ageRange,
    required String biologicalSex,
  }) async {
    savedName = name;
    return {'status': 'success'};
  }
}
