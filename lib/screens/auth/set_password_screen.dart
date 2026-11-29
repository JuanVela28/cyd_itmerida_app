import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/institutional_logos.dart';

class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  String _password = '';
  String _confirmation = '';

  bool _isSaving = false;
  bool _showPassword = false;
  bool _showConfirmation = false;
  String? _errorMessage;

  Future<void> _savePassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final supabase = Supabase.instance.client;

    if (supabase.auth.currentSession == null) {
      setState(() {
        _errorMessage = 'La invitación no tiene una sesión válida.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      // Save the password in Supabase Auth.
      final response = await supabase.auth.updateUser(
        UserAttributes(password: _password),
      );

      if (response.user == null) {
        throw StateError('No se pudo actualizar la contraseña.');
      }

      // Mark the initial setup as completed.
      await supabase.rpc('complete_initial_password_setup');

      // The user must sign in with the new password.
      await supabase.auth.signOut();

      if (!mounted) return;

      context.go('/login');
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error is AuthException
            ? error.message
            : 'No se pudo completar la configuración. '
                  'Inténtalo nuevamente.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email;

    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Column(
                children: [
                  const InstitutionalLogos(height: 52, withBackground: true),
                  const SizedBox(height: 25),

                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.lock_reset_rounded,
                            size: 42,
                            color: AppColors.primaryGuinda,
                          ),
                          const SizedBox(height: 12),

                          const Text(
                            'Bienvenido a CyD ITMérida',
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 8),

                          const Text(
                            'Establece una contraseña para activar '
                            'el acceso a tu cuenta institucional.',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 12),

                          if (email != null)
                            Text(
                              email,
                              style: const TextStyle(
                                color: AppColors.primaryGuinda,
                                fontWeight: FontWeight.w600,
                              ),
                            ),

                          const SizedBox(height: 22),

                          TextFormField(
                            onChanged: (value) => _password = value,
                            obscureText: !_showPassword,
                            decoration: InputDecoration(
                              labelText: 'Nueva contraseña',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _showPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _showPassword = !_showPassword;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if ((value?.length ?? 0) < 12) {
                                return 'Utiliza al menos 12 caracteres.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          TextFormField(
                            onChanged: (value) => _confirmation = value,
                            obscureText: !_showConfirmation,
                            decoration: InputDecoration(
                              labelText: 'Confirmar contraseña',
                              prefixIcon: const Icon(
                                Icons.verified_user_outlined,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _showConfirmation
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _showConfirmation = !_showConfirmation;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value != _password) {
                                return 'Las contraseñas no coinciden.';
                              }
                              return null;
                            },
                          ),

                          if (_errorMessage != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              _errorMessage!,
                              style: const TextStyle(color: AppColors.errorRed),
                            ),
                          ],

                          const SizedBox(height: 24),

                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _isSaving ? null : _savePassword,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primaryGuinda,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(48),
                              ),
                              child: Text(
                                _isSaving
                                    ? 'Guardando...'
                                    : 'Establecer contraseña',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
