import 'screens/shared/role_dashboard_screen.dart';
import 'screens/secretary/request_history_screen.dart';

import 'package:cyd_itmerida_app/screens/admin/admin_dashboard_screen.dart';
import 'package:cyd_itmerida_app/screens/admin/request_management_screen.dart';
import 'package:cyd_itmerida_app/screens/secretary/schedule_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import 'screens/requester/my_requests_screen.dart';
import 'screens/requester/requester_home_screen.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/requester/new_request/new_request_screen.dart';
import 'screens/admin/user_management_screen.dart';
import 'screens/auth/set_password_screen.dart';
import 'screens/secretary/request_history_screen.dart';

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'features/auth/auth_service.dart';

/// Notifies the router when authentication must be revalidated.
class _AuthRefreshNotifier extends ChangeNotifier with WidgetsBindingObserver {
  late final StreamSubscription<AuthState> _subscription;
  late final Timer _timer;

  _AuthRefreshNotifier() {
    WidgetsBinding.instance.addObserver(this);

    // Detect sign-in, sign-out and token refresh events.
    _subscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (_) => notifyListeners(),
    );

    // Revalidate while the application remains open.
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => notifyListeners(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final _authRefreshNotifier = _AuthRefreshNotifier();

/// Configuración de las rutas de navegación.
final GoRouter _router = GoRouter(
  initialLocation: '/login',

  refreshListenable: _authRefreshNotifier,

  redirect: (context, state) async {
    final path = state.uri.path;
    final supabase = Supabase.instance.client;
    final authService = AuthService();

    final session = supabase.auth.currentSession;

    if (session == null) {
      return path == '/login' ? null : '/login';
    }

    try {
      // Validate active account and institutional role.
      final role = await authService.getCurrentUserRole();

      if (role == 'unauthenticated') {
        return '/login';
      }

      // Check whether the user must create their password.
      final profile = await supabase
          .from('profiles')
          .select('must_set_password')
          .eq('id', session.user.id)
          .single();

      final requiresSetup = profile['must_set_password'] == true;

      if (requiresSetup) {
        return path == '/set-password' ? null : '/set-password';
      }

      final homeRoute = switch (role) {
        'admin' => '/admin',
        'secretary' => '/secretary',
        'staff' => '/staff',
        'requester' => '/requester',
        _ => '/login',
      };

      if (path == '/login' || path == '/set-password') {
        return homeRoute == '/login' ? null : homeRoute;
      }

      final hasAccess = switch (role) {
        'admin' => path == '/admin' || path.startsWith('/admin/'),
        'secretary' => path == '/secretary' || path.startsWith('/secretary/'),
        'staff' => path == '/staff' || path.startsWith('/staff/'),
        'requester' => path == '/requester' || path.startsWith('/requester/'),
        _ => false,
      };

      return hasAccess ? null : homeRoute;
    } on InactiveAccountException {
      return '/login';
    } catch (error) {
      debugPrint('Error al validar acceso: $error');

      return path == '/login' ? null : '/login';
    }
  },

  routes: [
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(
      path: '/set-password',
      builder: (context, state) => const SetPasswordScreen(),
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => const AdminDashboardScreen(),
    ),

    GoRoute(
      path: '/admin/schedule',
      builder: (context, state) => const ScheduleScreen(canCreateEvents: true),
    ),

    GoRoute(
      path: '/admin/requests',
      builder: (context, state) => const RequestManagementScreen(),
    ),
    GoRoute(
      path: '/admin/history',
      builder: (context, state) => const RequestHistoryScreen(),
    ),
    GoRoute(
      path: '/admin/users',
      builder: (context, state) => const UserManagementScreen(),
    ),

    // ==================================
    // SECRETARÍA
    // ==================================
    GoRoute(
      path: '/secretary',
      builder: (context, state) => const SecretaryDashboardScreen(),
    ),

    GoRoute(
      path: '/secretary/schedule',
      builder: (context, state) => const ScheduleScreen(canCreateEvents: true),
    ),

    GoRoute(
      path: '/secretary/requests',
      builder: (context, state) =>
          const RequestManagementScreen(canChangeStatus: false),
    ),

    GoRoute(
      path: '/secretary/history',
      builder: (context, state) => const RequestHistoryScreen(),
    ),

    // ==================================
    // STAFF / PERSONAL
    // ==================================
    GoRoute(
      path: '/staff',
      builder: (context, state) => const StaffDashboardScreen(),
    ),

    GoRoute(
      path: '/staff/schedule',
      builder: (context, state) => const ScheduleScreen(canCreateEvents: false),
    ),

    GoRoute(
      path: '/requester',
      builder: (context, state) => const RequesterHomeScreen(),
    ),

    GoRoute(
      path: '/requester/new',
      builder: (context, state) => const NewRequestScreen(),
    ),

    GoRoute(
      path: '/requester/requests',
      builder: (context, state) => const MyRequestsScreen(),
    ),
  ],
);

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'CyD ITMérida',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // Configuración de navegación.
      routerConfig: _router,
    );
  }
}
