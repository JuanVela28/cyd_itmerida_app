import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

import '../notifications/notification_service.dart';

class InactiveAccountException implements Exception {
  const InactiveAccountException();

  @override
  String toString() {
    return 'Esta cuenta está desactivada. '
        'Contacta al Departamento de Comunicación y Difusión.';
  }
}

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Servicio de notificaciones Firebase.
  final NotificationService _notificationService = NotificationService();

  User? get currentUser => _supabase.auth.currentUser;

  Future<String> signInAndGetRole({
    required String email,
    required String password,
  }) async {
    final response = await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    if (response.user == null) {
      throw Exception('No se pudo iniciar sesión.');
    }

    // Validate the account and retrieve its role.
    final role = await getCurrentUserRole();

    // Initialize Firebase notifications and synchronize the FCM token.
    await _notificationService.initializeAndSyncToken();

    return role;
  }

  /// Validates the account status and returns the current role.
  Future<String> getCurrentUserRole() async {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      return 'unauthenticated';
    }

    // Check the account status directly in Supabase.
    final isActive = await _supabase.rpc('is_current_account_active');

    if (isActive != true) {
      // Prevent a deactivated account from staying signed in.
      await _supabase.auth.signOut();

      throw const InactiveAccountException();
    }

    // Retrieve the role only after validating account status.
    final profile = await _supabase
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .single();

    return profile['role'] as String;
  }

  Future<String> getCurrentUserName() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return 'Administración';

    final data = await _supabase
        .from('profiles')
        .select('full_name')
        .eq('id', userId)
        .maybeSingle();

    final fullName = data?['full_name'] as String?;
    if (fullName == null || fullName.trim().isEmpty) {
      return 'Administración';
    }

    return fullName.trim();
  }

  Future<void> signOut() async {
    try {
      await _notificationService.clearToken();
    } catch (error) {
      debugPrint('No se pudo limpiar el token FCM: $error');
    }

    await _supabase.auth.signOut();
  }
}
