import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/supabase_config.dart';
import '../core/config/env.dart';
import 'locale_provider.dart';
import 'transitions.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/biometrics/presentation/biometrics_page.dart';
import '../features/dashboard/presentation/home_page.dart';
import '../features/nutrition/presentation/food_search_page.dart';
import '../features/nutrition/presentation/nutrition_coach_page.dart';
import '../features/nutrition/presentation/nutrition_page.dart';
import '../features/profile/presentation/profile_providers.dart';
import '../features/profile/presentation/profile_setup_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/workouts/presentation/progress_page.dart';
import '../features/workouts/presentation/workouts_page.dart';
import '../features/demo/presentation/demo_preview_page.dart';

// Profile provider lives in profile_providers.dart to avoid duplication.

Future<String?> appRedirect({
  required String location,
  required bool isAuthenticated,
  required bool demoMode,
  Future<bool> Function()? hasProfile,
}) async {
  if (location == '/demo') return demoMode ? null : '/login';
  final isAuthRoute = location == '/login' || location == '/register';
  final isProfileRoute = location == '/profile-setup';
  final isProtectedRoute = {
    '/home',
    '/workouts',
    '/progress',
    '/nutrition',
    '/nutrition-coach',
    '/foods',
    '/biometrics',
    '/profile',
    '/settings',
  }.contains(location);

  if (!isAuthenticated) return isAuthRoute ? null : '/login';
  if (isAuthRoute) {
    return await hasProfile!() ? '/home' : '/profile-setup';
  }
  if (isProfileRoute) {
    return await hasProfile!() ? '/home' : null;
  }
  if (isProtectedRoute) {
    return await hasProfile!() ? null : '/profile-setup';
  }
  return '/home';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier();
  final router = GoRouter(
    initialLocation: '/login',
    refreshListenable: refresh,
    redirect: (context, state) async {
      final client = SupabaseConfig.client;
      final isAuthenticated = client?.auth.currentSession != null;
      return appRedirect(
        location: state.matchedLocation,
        isAuthenticated: isAuthenticated,
        demoMode: AppEnv.demoMode,
        hasProfile: () async {
          final repo = ref.read(profileRepositoryProvider);
          return repo == null ? false : repo.hasCurrentProfile();
        },
      );
    },
    routes: [
      GoRoute(
        path: '/login',
        pageBuilder: (_, state) => FitForgePageTransitions.fadeThrough(
          state: state,
          child: const LoginPage(),
        ),
      ),
      if (AppEnv.demoMode)
        GoRoute(
          path: '/demo',
          pageBuilder: (_, state) => FitForgePageTransitions.fadeThrough(
            state: state,
            child: Consumer(
              builder: (context, ref, _) {
                final isArabic = ref.watch(localeProvider).languageCode == 'ar';
                return DemoPreviewPage(
                  arabic: isArabic,
                  onToggleLanguage: () =>
                      ref.read(localeProvider.notifier).toggle(),
                );
              },
            ),
          ),
        ),
      GoRoute(
        path: '/register',
        pageBuilder: (_, state) => FitForgePageTransitions.sharedAxis(
          state: state,
          child: const RegisterPage(),
        ),
      ),
      GoRoute(
        path: '/profile-setup',
        pageBuilder: (_, state) => FitForgePageTransitions.sharedAxis(
          state: state,
          child: const ProfileSetupPage(),
        ),
      ),
      GoRoute(
        path: '/profile',
        pageBuilder: (_, state) => FitForgePageTransitions.sharedAxis(
          state: state,
          child: const ProfileSetupPage(editing: true),
        ),
      ),
      GoRoute(
        path: '/home',
        pageBuilder: (_, state) => FitForgePageTransitions.fadeThrough(
          state: state,
          child: const HomePage(),
        ),
      ),
      GoRoute(
        path: '/workouts',
        pageBuilder: (_, state) => FitForgePageTransitions.fadeThrough(
          state: state,
          child: const WorkoutsPage(),
        ),
      ),
      GoRoute(
        path: '/progress',
        pageBuilder: (_, state) => FitForgePageTransitions.fadeThrough(
          state: state,
          child: const ProgressPage(),
        ),
      ),
      GoRoute(
        path: '/nutrition',
        pageBuilder: (_, state) => FitForgePageTransitions.fadeThrough(
          state: state,
          child: const NutritionPage(),
        ),
      ),
      GoRoute(
        path: '/nutrition-coach',
        pageBuilder: (_, state) => FitForgePageTransitions.sharedAxis(
          state: state,
          child: const NutritionCoachPage(),
        ),
      ),
      GoRoute(
        path: '/foods',
        pageBuilder: (_, state) => FitForgePageTransitions.sharedAxis(
          state: state,
          child: const FoodSearchPage(),
        ),
      ),
      GoRoute(
        path: '/biometrics',
        pageBuilder: (_, state) => FitForgePageTransitions.sharedAxis(
          state: state,
          child: const BiometricsPage(),
        ),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (_, state) => FitForgePageTransitions.sharedAxis(
          state: state,
          child: const SettingsPage(),
        ),
      ),
    ],
    errorBuilder: (_, state) => Scaffold(
      body: Center(
        child: Semantics(
          container: true,
          liveRegion: true,
          label: 'خطأ في التنقل',
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'تعذر العثور على هذه الصفحة\n${state.uri}',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ),
  );

  ref.onDispose(() {
    refresh.dispose();
    router.dispose();
  });
  return router;
});

class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier() {
    final client = SupabaseConfig.client;
    if (client == null) return;
    _subscription = client.auth.onAuthStateChange.listen(
      (_) => notifyListeners(),
    );
  }

  StreamSubscription<AuthState>? _subscription;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
