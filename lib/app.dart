import 'package:cyd_itmerida_app/screens/admin/admin_dashboard_screen.dart';
import 'package:cyd_itmerida_app/screens/admin/request_management_screen.dart';
import 'package:cyd_itmerida_app/screens/secretary/schedule_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/shared/role_dashboard_screen.dart';
import 'screens/secretary/request_history_screen.dart';
import 'screens/requester/my_requests_screen.dart';
import 'screens/requester/requester_home_screen.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/requester/new_request/new_request_screen.dart';
import 'screens/admin/user_management_screen.dart';
import 'screens/auth/set_password_screen.dart';
import 'features/auth/auth_service.dart';
import 'screens/shared/notification_center_screen.dart';
import 'screens/shared/feedback_conversation_screen.dart';

import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'features/notifications/notification_service.dart';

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

    // ==================================
    // ADMINISTRADOR(ES)
    // ==================================
    GoRoute(
      path: '/admin',
      builder: (context, state) => const AdminDashboardScreen(),
      routes: [
        GoRoute(
          path: 'notifications',
          builder: (context, state) => const NotificationCenterScreen(),
        ),
      ],
    ),

    GoRoute(
      path: '/admin/schedule',
      builder: (context, state) {
        final initialDate = state.extra is DateTime
            ? state.extra as DateTime
            : null;
        return ScheduleScreen(canCreateEvents: true, initialDate: initialDate);
      },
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
    GoRoute(
      path: '/admin/feedback/:requestId',
      builder: (context, state) => FeedbackConversationScreen(
        requestId: state.pathParameters['requestId']!,
      ),
    ),
    // ==================================
    // SECRETARÍA
    // ==================================
    GoRoute(
      path: '/secretary',
      builder: (context, state) => const SecretaryDashboardScreen(),
      routes: [
        GoRoute(
          path: 'notifications',
          builder: (context, state) => const NotificationCenterScreen(),
        ),
      ],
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
    GoRoute(
      path: '/secretary/feedback/:requestId',
      builder: (context, state) => FeedbackConversationScreen(
        requestId: state.pathParameters['requestId']!,
      ),
    ),
    // ==================================
    // STAFF / PERSONAL
    // ==================================
    GoRoute(
      path: '/staff',
      builder: (context, state) => const StaffDashboardScreen(),
      routes: [
        GoRoute(
          path: 'notifications',
          builder: (context, state) => const NotificationCenterScreen(),
        ),
      ],
    ),

    GoRoute(
      path: '/staff/schedule',
      builder: (context, state) => const ScheduleScreen(canCreateEvents: false),
    ),

    GoRoute(
      path: '/requester',
      builder: (context, state) => const RequesterHomeScreen(),
      routes: [
        GoRoute(
          path: 'notifications',
          builder: (context, state) => const NotificationCenterScreen(),
        ),
      ],
    ),

    GoRoute(
      path: '/requester/new',
      builder: (context, state) => const NewRequestScreen(),
    ),

    GoRoute(
      path: '/requester/requests',
      builder: (context, state) => const MyRequestsScreen(),
    ),
    GoRoute(
      path: '/requester/feedback/:requestId',
      builder: (context, state) => FeedbackConversationScreen(
        requestId: state.pathParameters['requestId']!,
      ),
    ),
  ],
);

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _supabase = Supabase.instance.client;
  final _notifications = NotificationService();
  StreamSubscription<RemoteMessage>? _remoteTaps;
  StreamSubscription<String>? _localTaps;
  String? _restoredUser;
  String? _pendingId;
  String? _pendingUser;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _restoredUser = _supabase.auth.currentUser?.id;
    _router.routerDelegate.addListener(_onRouteReady);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _remoteTaps = FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => _queueTap(message.data['notification_id']?.toString()),
      );
      _localTaps = _notifications.notificationTaps.listen(_queueTap);
      unawaited(_readInitialNotification());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRouteReady());
  }

  Future<void> _readInitialNotification() async {
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (!mounted) return;
      _queueTap(message?.data['notification_id']?.toString());
      final localId = await _notifications.getInitialLocalNotification();
      if (mounted) _queueTap(localId);
    } catch (error) {
      debugPrint('No se pudo recuperar la notificación inicial: $error');
    }
  }

  void _queueTap(String? id) {
    final userId = _supabase.auth.currentUser?.id;
    if (!mounted || id == null || id.isEmpty || userId == null) return;
    _pendingId = id;
    _pendingUser = userId;
    _onRouteReady();
  }

  void _onRouteReady() {
    if (!mounted) return;
    final path = _router.routerDelegate.currentConfiguration.uri.path;
    final parts = path.split('/');
    final role = parts.length > 1 ? parts[1] : '';
    if (!const ['admin', 'secretary', 'staff', 'requester'].contains(role))
      return;
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    // Solo al restaurar una sesión existente: el login ya sincroniza su token.
    if (_restoredUser == userId) {
      _restoredUser = null;
      unawaited(_notifications.initializeAndSyncToken());
    } else {
      _restoredUser = null;
    }

    if (_pendingId == null || _opening) return;
    final id = _pendingId!;
    final owner = _pendingUser;
    _pendingId = null;
    _pendingUser = null;
    if (owner != userId) return;
    _opening = true;
    unawaited(_openNotification(id, userId, role));
  }

  Future<void> _openNotification(String id, String userId, String role) async {
    try {
      // No abrir avisos de una cuenta anterior en un dispositivo compartido.
      final row = await _supabase
          .from('notifications')
          .select('id')
          .eq('id', id)
          .eq('user_id', userId)
          .maybeSingle();
      if (!mounted || row == null || _supabase.auth.currentUser?.id != userId)
        return;
      final currentPath = _router.routerDelegate.currentConfiguration.uri.path;
      if (currentPath != '/$role' && !currentPath.startsWith('/$role/')) return;
      final target = '/$role/notifications';
      if (currentPath != target) _router.go(target);
    } catch (error) {
      debugPrint('No se pudo abrir la notificación: $error');
    } finally {
      _opening = false;
      if (mounted && _pendingId != null) _onRouteReady();
    }
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_onRouteReady);
    _remoteTaps?.cancel();
    _localTaps?.cancel();
    super.dispose();
  }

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
