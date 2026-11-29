import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../features/auth/auth_service.dart';

class RoleAccountHeader extends StatefulWidget {
  final String roleLabel;
  final String description;

  const RoleAccountHeader({
    super.key,
    required this.roleLabel,
    required this.description,
  });

  @override
  State<RoleAccountHeader> createState() => _RoleAccountHeaderState();
}

class _RoleAccountHeaderState extends State<RoleAccountHeader> {
  final _authService = AuthService();

  String _userName = 'Cargando usuario...';
  String _department = '';
  bool _isSigningOut = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) return;

    try {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('full_name, department')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;

      final name = profile?['full_name']?.toString().trim() ?? '';
      final department = profile?['department']?.toString().trim() ?? '';

      setState(() {
        _userName = name.isEmpty ? 'Usuario' : name;
        _department = department.isEmpty
            ? 'Departamento no registrado'
            : department;
      });
    } catch (error) {
      debugPrint('Error al cargar el perfil: $error');

      if (!mounted) return;

      setState(() {
        _userName = 'Usuario';
        _department = 'Departamento no disponible';
      });
    }
  }

  Future<void> _signOut() async {
    if (_isSigningOut) return;

    setState(() => _isSigningOut = true);

    try {
      await _authService.signOut();

      if (!mounted) return;

      context.go('/login');
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo cerrar sesión. Inténtalo nuevamente.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryGuinda, AppColors.primaryGuindaDark],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'PANEL DE ${widget.roleLabel.toUpperCase()}',
                  style: const TextStyle(
                    color: AppColors.secondaryGold,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar sesión',
                onPressed: _isSigningOut ? null : _signOut,
                icon: _isSigningOut
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.logout_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Hola, $_userName',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.apartment_rounded,
                size: 15,
                color: Colors.white70,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _department,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            widget.description,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
