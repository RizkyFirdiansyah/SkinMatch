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
import 'package:skinmatch/features/profile/presentation/skin_type_questionnaire_screen.dart';

void main() {
  test(
    'questionnaire skin type update only sends the selected skin type',
    () async {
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

      await apiClient.updateSkinType(skinType: 'sensitif');

      expect(requests, hasLength(1));
      expect(requests.single.url.path, '/api/profile');
      expect(requests.single.method, 'PUT');
      expect(jsonDecode(requests.single.body), {'skin_type': 'sensitif'});
    },
  );

  test('initial profile setup sends demographics and questionnaire result together', () async {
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

    await apiClient.completeProfileSetup(
      name: 'Nadia Putri',
      ageRange: '18-24',
      biologicalSex: 'female',
      skinType: 'kering',
    );

    expect(jsonDecode(requests.single.body), {
      'name': 'Nadia Putri',
      'skin_type': 'kering',
      'age_range': '18-24',
      'biological_sex': 'female',
    });
  });

  testWidgets('answers produce a result that can be saved to the profile', (
    tester,
  ) async {
    final apiClient = _QuestionnaireApiClient();
    final router = GoRouter(
      initialLocation: AppRoutes.profileSetup,
      routes: [
        GoRoute(
          path: AppRoutes.profileSetup,
          builder: (_, _) => const SkinTypeQuestionnaireScreen(
            initialName: 'Nadia Putri',
            initialAgeRange: '18-24',
            initialBiologicalSex: 'FEMALE',
          ),
        ),
        GoRoute(
          path: AppRoutes.home,
          builder: (_, _) => const Scaffold(body: Text('Home screen')),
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

    const oilyAnswers = [
      'Mengilap dan berminyak',
      'Mengilap, terutama di dahi, hidung, dan dagu',
      'Sering tampak mengilap atau berminyak',
      'Pori terlihat jelas dan wajah cepat berminyak',
      'Muncul jerawat atau komedo baru',
      'Lebih sering berminyak daripada terasa kering',
    ];

    for (var index = 0; index < oilyAnswers.length; index++) {
      await tester.tap(find.text(oilyAnswers[index]));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(index == oilyAnswers.length - 1 ? 'Lihat hasil' : 'Lanjut'),
      );
      await tester.pumpAndSettle();
    }

    expect(find.text('Berminyak'), findsWidgets);
    await tester.tap(find.text('Simpan ke Profil'));
    await tester.pumpAndSettle();

    expect(apiClient.savedSkinType, 'berminyak');
    expect(apiClient.completedSetup, isTrue);
    expect(find.text('Home screen'), findsOneWidget);
  });

  testWidgets('retaking the questionnaire returns to the read-only profile', (
    tester,
  ) async {
    final apiClient = _QuestionnaireApiClient();
    final router = GoRouter(
      initialLocation: AppRoutes.profileQuestionnaire,
      routes: [
        GoRoute(
          path: AppRoutes.profileQuestionnaire,
          builder: (_, _) =>
              const SkinTypeQuestionnaireScreen(returnToProfile: true),
        ),
        GoRoute(
          path: AppRoutes.profile,
          builder: (_, _) => const Scaffold(body: Text('Profile screen')),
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

    const normalAnswers = [
      'Nyaman, tidak kering dan tidak berminyak',
      'Terasa nyaman dan tidak terlalu mengilap',
      'Terasa seimbang dan nyaman',
      'Pori tidak terlalu terlihat dan minyak seimbang',
      'Biasanya cocok, tidak ada keluhan',
      'Jarang; kulit biasanya terasa nyaman',
    ];
    for (var index = 0; index < normalAnswers.length; index++) {
      await tester.tap(find.text(normalAnswers[index]));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(index == normalAnswers.length - 1 ? 'Lihat hasil' : 'Lanjut'),
      );
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Simpan ke Profil'));
    await tester.pumpAndSettle();

    expect(apiClient.savedSkinType, 'normal');
    expect(apiClient.completedSetup, isFalse);
    expect(find.text('Profile screen'), findsOneWidget);
  });
}

class _QuestionnaireApiClient extends ApiClient {
  String? savedSkinType;
  bool completedSetup = false;

  @override
  Future<Map<String, dynamic>> updateSkinType({
    required String skinType,
  }) async {
    savedSkinType = skinType;
    return {'status': 'success'};
  }

  @override
  Future<Map<String, dynamic>> completeProfileSetup({
    required String name,
    required String skinType,
    required String ageRange,
    required String biologicalSex,
  }) async {
    completedSetup = true;
    savedSkinType = skinType;
    return {'status': 'success'};
  }
}
