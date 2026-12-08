import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../localization/app_localizations.dart';
import '../network/api_client.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/profile/presentation/skin_profile_screen.dart';
import '../../features/profile/presentation/skin_type_questionnaire_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/profile_details_screen.dart';
import '../../features/profile/presentation/preferences_screen.dart';
import '../../features/profile/presentation/privacy_data_screen.dart';
import '../../features/profile/presentation/help_about_screen.dart';
import '../../features/profile/presentation/saved_products_screen.dart';
import '../../features/analysis/presentation/result_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/product_search/presentation/product_search_screen.dart';
import '../../features/scanner/presentation/camera_screen.dart';
import '../../shared/widgets/main_shell.dart';
import '../../features/history/presentation/history_screen.dart';

// ── Route Paths ──────────────────────────────────────────────────────────────
abstract class AppRoutes {
  static const String welcome = '/welcome';
  static const String auth = '/auth';
  static const String forgotPassword = '/forgot-password';
  static const String profile = '/profile';
  static const String profileDetails = '/profile/edit';
  static const String profileSetup = '/profile-setup';
  static const String profileSetupQuestionnaire =
      '/profile-setup/questionnaire';
  static const String profileQuestionnaire = '/profile/questionnaire';
  static const String preferences = '/preferences';
  static const String privacyData = '/privacy-data';
  static const String helpAbout = '/help-about';
  static const String savedProducts = '/saved-products';
  static const String shell = '/';
  static const String home = '/home';
  static const String scan = '/scan';
  static const String analysis = '/analysis/:id';
  static const String history = '/history';
  static const String productSearch = '/products/search';

  static String analysisPath(String id) => '/analysis/$id';
}

// ── Router Provider ──────────────────────────────────────────────────────────
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.welcome,
    debugLogDiagnostics: true,
    routes: [
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),

      // Auth — standalone (Masuk / Daftar Akun Baru)
      GoRoute(
        path: AppRoutes.auth,
        builder: (context, state) => const AuthScreen(),
      ),

      // Lupa Kata Sandi — standalone
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),

      // Profile setup — standalone
      GoRoute(
        path: AppRoutes.profileSetup,
        builder: (context, state) => const SkinProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.profileSetupQuestionnaire,
        builder: (context, state) {
          final details = state.extra;
          if (details is! Map<String, String> ||
              details['name'] == null ||
              details['age_range'] == null ||
              details['biological_sex'] == null) {
            return const SkinProfileScreen();
          }
          return SkinTypeQuestionnaireScreen(
            initialName: details['name'],
            initialAgeRange: details['age_range'],
            initialBiologicalSex: details['biological_sex'],
          );
        },
      ),
      GoRoute(
        path: AppRoutes.profileQuestionnaire,
        builder: (context, state) =>
            const SkinTypeQuestionnaireScreen(returnToProfile: true),
      ),
      GoRoute(
        path: AppRoutes.preferences,
        pageBuilder: (context, state) =>
            _fadeTransition(state, const PreferencesScreen()),
      ),
      GoRoute(
        path: AppRoutes.privacyData,
        pageBuilder: (context, state) =>
            _fadeTransition(state, const PrivacyDataScreen()),
      ),
      GoRoute(
        path: AppRoutes.helpAbout,
        pageBuilder: (context, state) =>
            _fadeTransition(state, const HelpAboutScreen()),
      ),
      GoRoute(
        path: AppRoutes.savedProducts,
        pageBuilder: (context, state) =>
            _fadeTransition(state, const SavedProductsScreen()),
      ),

      // Main Shell — with Bottom Navigation Bar
      ShellRoute(
        // Jika file MainShell belum ada/error, sementara ubah ke:
        // builder: (context, state, child) => Scaffold(body: child),
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.profile,
            pageBuilder: (context, state) =>
                _fadeTransition(state, const ProfileScreen()),
          ),
          GoRoute(
            path: AppRoutes.profileDetails,
            pageBuilder: (context, state) =>
                _fadeTransition(state, const ProfileDetailsScreen()),
          ),
          GoRoute(
            path: AppRoutes.home,
            pageBuilder: (context, state) =>
                _fadeTransition(state, const HomeScreen()),
          ),
          GoRoute(
            path: AppRoutes.scan,
            pageBuilder: (context, state) =>
                _fadeTransition(state, const CameraScreen()),
          ),
          GoRoute(
            path: AppRoutes.productSearch,
            pageBuilder: (context, state) =>
                _fadeTransition(state, const ProductSearchScreen()),
          ),
          GoRoute(
            path: AppRoutes.history,
            pageBuilder: (context, state) =>
                _fadeTransition(state, const HistoryScreen()),
          ),
        ],
      ),

      // Analysis Result — full screen (no nav)
      GoRoute(
        path: AppRoutes.analysis,
        pageBuilder: (context, state) {
          final scanId = state.pathParameters['id'] ?? '';
          return _fadeTransition(state, ResultScreen(scanId: scanId));
        },
      ),
    ],

    // Redirect root to home
    redirect: (context, state) async {
      final path = state.uri.path;
      if (path == AppRoutes.shell) return AppRoutes.home;

      final api = ref.read(apiClientProvider);
      final hasSession = await api.hasSession();
      final isPublicRoute =
          path == AppRoutes.welcome ||
          path == AppRoutes.auth ||
          path == AppRoutes.forgotPassword;

      if (!hasSession) return isPublicRoute ? null : AppRoutes.auth;
      final isInitialProfileRoute =
          path == AppRoutes.profileSetup ||
          path == AppRoutes.profileSetupQuestionnaire;
      if (isInitialProfileRoute || path == AppRoutes.profileQuestionnaire) {
        try {
          final profile = await api.getProfile();
          final isComplete = _hasCompleteSkinProfile(profile);
          if (isInitialProfileRoute && isComplete) return AppRoutes.home;
          if (path == AppRoutes.profileQuestionnaire && !isComplete) {
            return AppRoutes.profileSetup;
          }
        } on ApiException catch (error) {
          if (error.statusCode == 401) {
            await api.logout();
            return AppRoutes.auth;
          }
        }
      }
      if (path == AppRoutes.auth || path == AppRoutes.welcome) {
        try {
          final profile = await api.getProfile();
          return _hasCompleteSkinProfile(profile)
              ? AppRoutes.home
              : AppRoutes.profileSetup;
        } on ApiException catch (error) {
          if (error.statusCode == 401) {
            await api.logout();
          }
          return null;
        }
      }
      return null;
    },

    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('${context.tr('Route tidak ditemukan')}: ${state.uri}'),
      ),
    ),
  );
});

bool _hasCompleteSkinProfile(Map<String, dynamic> profile) =>
    profile['profile_completed'] == true &&
    profile['skin_type'] != null &&
    profile['age_range'] != null &&
    profile['biological_sex'] != null;

// ── Transition Helper ─────────────────────────────────────────────────────────
CustomTransitionPage<void> _fadeTransition(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}
