import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_colors.dart';
import 'core/localization/app_localizations.dart';
import 'core/preferences/app_preferences.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Status bar style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Lock to portrait
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Baca preferensi sebelum frame pertama supaya tema/bahasa tersimpan tidak
  // sempat tampil sebagai default lalu berubah (flash).
  final initialPreferences = await _loadPreferences();

  runApp(
    ProviderScope(
      overrides: [
        appPreferencesProvider.overrideWith(
          () => AppPreferencesController(initial: initialPreferences),
        ),
      ],
      child: const SkinMatchApp(),
    ),
  );
}

Future<AppPreferences> _loadPreferences() async {
  try {
    return await AppPreferencesController.load();
  } catch (_) {
    // Kegagalan penyimpanan tidak boleh menggagalkan peluncuran aplikasi.
    return const AppPreferences();
  }
}

class SkinMatchApp extends ConsumerStatefulWidget {
  const SkinMatchApp({super.key});

  @override
  ConsumerState<SkinMatchApp> createState() => _SkinMatchAppState();
}

class _SkinMatchAppState extends ConsumerState<SkinMatchApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(appPreferencesProvider).valueOrNull ??
        const AppPreferences();
    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    AppColors.configure(
      themeMode: preferences.themeMode,
      platformBrightness: platformBrightness,
    );
    final router = ref.watch(appRouterProvider);
    final resolvedBrightness = switch (preferences.themeMode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => platformBrightness,
    };

    return MaterialApp.router(
      // AppColors memakai nilai statis yang ditentukan tema aktif. Saat
      // brightness berubah, remount MaterialApp agar seluruh halaman dibangun
      // ulang dengan warna tema baru. GoRouter disimpan di provider sehingga
      // posisi navigasi tetap.
      key: ValueKey(resolvedBrightness),
      title: 'SkinMatch',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: preferences.themeMode,
      locale: Locale(preferences.language.languageCode),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) => KeyedSubtree(
        key: ValueKey(
          '${preferences.themeMode.name}-${platformBrightness.name}-'
          '${preferences.language.languageCode}',
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
