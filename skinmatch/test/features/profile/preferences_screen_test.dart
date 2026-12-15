import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:skinmatch/core/constants/app_colors.dart';
import 'package:skinmatch/core/preferences/app_preferences.dart';
import 'package:skinmatch/core/routing/app_router.dart';
import 'package:skinmatch/features/profile/presentation/preferences_screen.dart';
import 'package:skinmatch/main.dart';
import 'package:skinmatch/shared/widgets/main_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dark theme foreground accents meet WCAG contrast on their surfaces', () {
    AppColors.configure(
      themeMode: ThemeMode.dark,
      platformBrightness: Brightness.light,
    );
    addTearDown(
      () => AppColors.configure(
        themeMode: ThemeMode.system,
        platformBrightness: Brightness.light,
      ),
    );

    expect(
      _contrastRatio(AppColors.primaryAccent, AppColors.cardSurface),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(AppColors.statusSafe, AppColors.statusSafeBg),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(AppColors.statusWarningDark, AppColors.statusWarningBg),
      greaterThanOrEqualTo(4.5),
    );
    expect(AppColors.primaryDark, const Color(0xFF1F382B));
  });

  test('perubahan bahasa dan tema beruntun tidak saling menimpa', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(appPreferencesProvider.future);

    final controller = container.read(appPreferencesProvider.notifier);
    final languageChange = controller.setLanguage(AppLanguage.english);
    final themeChange = controller.setThemeMode(ThemeMode.dark);
    await Future.wait([languageChange, themeChange]);

    final preferences = container.read(appPreferencesProvider).requireValue;
    expect(preferences.language, AppLanguage.english);
    expect(preferences.themeMode, ThemeMode.dark);
  });

  testWidgets('preferensi tersimpan dipakai sejak frame pertama', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    addTearDown(
      () => AppColors.configure(
        themeMode: ThemeMode.system,
        platformBrightness: Brightness.light,
      ),
    );
    final router = GoRouter(
      initialLocation: '/probe',
      routes: [
        GoRoute(path: '/probe', builder: (_, _) => const _ThemeProbeScreen()),
      ],
    );
    addTearDown(router.dispose);

    final container = ProviderContainer(
      overrides: [
        appRouterProvider.overrideWithValue(router),
        appPreferencesProvider.overrideWith(
          () => AppPreferencesController(
            initial: const AppPreferences(themeMode: ThemeMode.dark),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SkinMatchApp(),
      ),
    );

    expect(container.read(appPreferencesProvider).isLoading, isFalse);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
  });

  testWidgets('tema baru ikut diterapkan pada halaman sebelumnya', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    AppColors.configure(
      themeMode: ThemeMode.system,
      platformBrightness: Brightness.light,
    );
    addTearDown(
      () => AppColors.configure(
        themeMode: ThemeMode.system,
        platformBrightness: Brightness.light,
      ),
    );
    final router = GoRouter(
      initialLocation: '/probe',
      routes: [
        GoRoute(path: '/probe', builder: (_, _) => const _ThemeProbeScreen()),
        GoRoute(path: '/prefs', builder: (_, _) => const PreferencesScreen()),
      ],
    );
    addTearDown(router.dispose);

    final container = ProviderContainer(
      overrides: [appRouterProvider.overrideWithValue(router)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SkinMatchApp(),
      ),
    );
    await tester.pumpAndSettle();

    Color probeColor() => tester
        .widget<Container>(find.byKey(const Key('theme-probe')))
        .color!;

    expect(probeColor(), const Color(0xFFFFFFFF));

    router.push('/prefs');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    expect(AppColors.cardSurface, isNot(const Color(0xFFFFFFFF)));

    router.pop();
    await tester.pumpAndSettle();
    expect(probeColor(), AppColors.cardSurface);
  });

  testWidgets('language and theme selections apply immediately', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final router = GoRouter(
      initialLocation: AppRoutes.preferences,
      routes: [
        GoRoute(
          path: AppRoutes.preferences,
          pageBuilder: (_, state) => CustomTransitionPage<void>(
            key: state.pageKey,
            child: const PreferencesScreen(),
            transitionDuration: const Duration(milliseconds: 220),
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        ),
        ShellRoute(
          builder: (_, _, child) => MainShell(child: child),
          routes: [
            GoRoute(
              path: AppRoutes.profile,
              builder: (_, _) => const _InteractiveProfileScreen(),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    final container = ProviderContainer(
      overrides: [appRouterProvider.overrideWithValue(router)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SkinMatchApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BAHASA'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('LANGUAGE'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(
      container.read(appPreferencesProvider).valueOrNull?.themeMode,
      ThemeMode.dark,
    );
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(
      container.read(appPreferencesProvider).valueOrNull?.themeMode,
      ThemeMode.light,
    );
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Tap interaction test'), findsOneWidget);
    await tester.tap(find.text('Tap interaction test'));
    await tester.pumpAndSettle();
    expect(find.text('Clicked'), findsOneWidget);
  });
}

double _contrastRatio(Color foreground, Color background) {
  final foregroundLuminance = foreground.computeLuminance();
  final backgroundLuminance = background.computeLuminance();
  final lighter = foregroundLuminance > backgroundLuminance
      ? foregroundLuminance
      : backgroundLuminance;
  final darker = foregroundLuminance > backgroundLuminance
      ? backgroundLuminance
      : foregroundLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

class _ThemeProbeScreen extends StatelessWidget {
  const _ThemeProbeScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        key: const Key('theme-probe'),
        color: AppColors.cardSurface,
      ),
    );
  }
}

class _InteractiveProfileScreen extends StatefulWidget {
  const _InteractiveProfileScreen();

  @override
  State<_InteractiveProfileScreen> createState() =>
      _InteractiveProfileScreenState();
}

class _InteractiveProfileScreenState extends State<_InteractiveProfileScreen> {
  bool _clicked = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => setState(() => _clicked = true),
          child: Text(_clicked ? 'Clicked' : 'Tap interaction test'),
        ),
      ),
    );
  }
}
