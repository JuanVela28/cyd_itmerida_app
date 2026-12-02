import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../features/auth/auth_service.dart';
import '../../features/requests/request_management_service.dart';
import '../../features/schedule/schedule_service.dart';
import '../../shared/models/schedule_event_model.dart';
import '../../shared/widgets/institutional_logos.dart';
import '../../shared/widgets/notification_bell.dart';

import 'package:flutter/services.dart';

/// Pantalla inicial del rol Secretaría.
class SecretaryDashboardScreen extends StatelessWidget {
  const SecretaryDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _RoleDashboard(isSecretary: true);
  }
}

/// Pantalla inicial del rol Personal (staff).
class StaffDashboardScreen extends StatelessWidget {
  const StaffDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _RoleDashboard(isSecretary: false);
  }
}

/// Estructura visual compartida por ambos paneles.
class _RoleDashboard extends StatefulWidget {
  final bool isSecretary;

  const _RoleDashboard({required this.isSecretary});

  @override
  State<_RoleDashboard> createState() => _RoleDashboardState();
}

class _RoleDashboardState extends State<_RoleDashboard> {
  final _supabase = Supabase.instance.client;
  final _authService = AuthService();
  final _requestService = RequestManagementService();
  final _scheduleService = ScheduleService();

  String _userName = 'Usuario';
  String _department = 'Departamento no registrado';

  bool _isLoading = true;
  bool _isSigningOut = false;
  String? _error;

  int _pendingCount = 0;
  int _reviewCount = 0;
  int _todayEventsCount = 0;

  List<ScheduleEventModel> _upcomingEvents = [];

  String get _roleName => widget.isSecretary ? 'Secretaría' : 'Personal';

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  /// Obtiene los datos reales de Supabase.
  Future<void> _loadDashboard() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        throw Exception('No existe una sesión activa.');
      }

      final profile = await _supabase
          .from('profiles')
          .select('full_name, department')
          .eq('id', user.id)
          .maybeSingle();

      final now = DateTime.now();

      final events = await _scheduleService.getEventsInRange(
        start: now,
        end: now.add(const Duration(days: 30)),
      );

      int pending = 0;
      int review = 0;

      // Solo Secretaría consulta los indicadores de solicitudes.
      if (widget.isSecretary) {
        final counts = await Future.wait<int>([
          _requestService.countRequestsByStatus('pending'),
          _requestService.countRequestsByStatus('under_review'),
        ]);

        pending = counts[0];
        review = counts[1];
      }

      final todayCount = events.where((event) {
        return event.startTime.year == now.year &&
            event.startTime.month == now.month &&
            event.startTime.day == now.day;
      }).length;

      final upcoming = events
          .where((event) => !event.startTime.isBefore(now))
          .take(5)
          .toList();

      final name = profile?['full_name']?.toString().trim() ?? '';

      final department = profile?['department']?.toString().trim() ?? '';

      if (!mounted) return;

      setState(() {
        _userName = name.isEmpty ? 'Usuario' : name;

        _department = department.isEmpty
            ? 'Departamento no registrado'
            : department;

        _pendingCount = pending;
        _reviewCount = review;
        _todayEventsCount = todayCount;
        _upcomingEvents = upcoming;
      });
    } catch (error) {
      debugPrint('Error al cargar el panel: $error');

      if (!mounted) return;

      setState(() {
        _error = 'No fue posible cargar toda la información.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Cierra la sesión y regresa al login.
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
          backgroundColor: AppColors.errorRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  /// Abre un módulo y actualiza el panel cuando el usuario regresa.
  Future<void> _openModule(String route) async {
    await context.push(route);

    if (!mounted) return;

    await _loadDashboard();
  }

  String _formatDateTime(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$day/$month/${date.year} · $hour:$minute';
  }

  /// Encabezado guinda con los dos logotipos institucionales.
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        22,
        MediaQuery.paddingOf(context).top + 20,
        22,
        32,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryGuinda, AppColors.primaryGuindaDark],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: InstitutionalLogos(height: 52)),
              NotificationBell(
                role: widget.isSecretary ? 'secretary' : 'staff',
              ),
              IconButton(
                tooltip: 'Cerrar sesión',
                onPressed: _isSigningOut ? null : _signOut,
                icon: _isSigningOut
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.logout_rounded, color: Colors.white),
              ),
            ],
          ),

          const SizedBox(height: 22),

          Text(
            'PANEL DE ${_roleName.toUpperCase()}',
            style: const TextStyle(
              color: AppColors.secondaryGold,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            'Hola, $_userName',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            widget.isSecretary
                ? 'Gestiona solicitudes y actividades institucionales.'
                : 'Consulta las actividades de Comunicación y Difusión.',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  /// Tarjeta de identificación del usuario.
  Widget _buildProfileCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 27,
            backgroundColor: AppColors.primaryGuindaLight,
            child: const Icon(
              Icons.person_rounded,
              color: AppColors.primaryGuinda,
              size: 28,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _userName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  'Rol: $_roleName',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.primaryGuinda,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  _department,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Indicador numérico del panel.
  Widget _buildStatCard({
    required String label,
    required int value,
    required Color background,
    required Color foreground,
  }) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 95),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 15),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: foreground,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Indicadores según los permisos de cada rol.
  Widget _buildStatistics() {
    return Row(
      children: [
        if (widget.isSecretary) ...[
          _buildStatCard(
            label: 'Pendientes',
            value: _pendingCount,
            background: AppColors.statusPendingBg,
            foreground: AppColors.statusPendingText,
          ),
          const SizedBox(width: 8),
          _buildStatCard(
            label: 'En revisión',
            value: _reviewCount,
            background: AppColors.statusReviewBg,
            foreground: AppColors.statusReviewText,
          ),
          const SizedBox(width: 8),
        ],
        _buildStatCard(
          label: 'Eventos hoy',
          value: _todayEventsCount,
          background: AppColors.statusDoneBg,
          foreground: AppColors.statusDoneText,
        ),
      ],
    );
  }

  /// Tarjeta que permite abrir un módulo.
  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required String route,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openModule(route),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 49,
                  height: 49,
                  decoration: BoxDecoration(
                    color: AppColors.primaryGuindaLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: AppColors.primaryGuinda, size: 25),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.textDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.secondaryGold,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Próximas actividades registradas en la agenda.
  Widget _buildUpcomingEvents() {
    if (_upcomingEvents.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.event_available_outlined,
              size: 35,
              color: AppColors.textMuted,
            ),
            SizedBox(height: 10),
            Text(
              'No hay próximas actividades registradas.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _upcomingEvents.map((event) {
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.event_note_rounded,
                color: AppColors.primaryGuinda,
                size: 24,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      _formatDateTime(event.startTime),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),

                    if (event.location != null &&
                        event.location!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        event.location!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.backgroundCream,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.backgroundCream,
        body: SafeArea(
          top: false,

          child: RefreshIndicator(
            color: AppColors.primaryGuinda,
            onRefresh: _loadDashboard,
            child: ListView(
              padding: EdgeInsets.zero,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _buildHeader(),

                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildProfileCard(),

                      if (_isLoading) ...[
                        const SizedBox(height: 15),
                        const LinearProgressIndicator(
                          color: AppColors.primaryGuinda,
                        ),
                      ],

                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(color: AppColors.errorRed),
                        ),
                        TextButton(
                          onPressed: _loadDashboard,
                          child: const Text('Reintentar'),
                        ),
                      ],

                      const SizedBox(height: 25),

                      const Text(
                        'Resumen general',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),

                      const SizedBox(height: 14),

                      _buildStatistics(),

                      const SizedBox(height: 28),

                      const Text(
                        'Módulos del sistema',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),

                      const SizedBox(height: 14),

                      if (widget.isSecretary) ...[
                        _buildMenuTile(
                          icon: Icons.inbox_rounded,
                          title: 'Solicitudes recibidas',
                          subtitle:
                              'Consultar solicitudes y agendar servicios.',
                          route: '/secretary/requests',
                        ),

                        _buildMenuTile(
                          icon: Icons.calendar_month_rounded,
                          title: 'Agenda institucional',
                          subtitle: 'Programar y gestionar actividades.',
                          route: '/secretary/schedule',
                        ),

                        _buildMenuTile(
                          icon: Icons.history_rounded,
                          title: 'Historial de movimientos',
                          subtitle: 'Consultar el registro de solicitudes.',
                          route: '/secretary/history',
                        ),
                      ] else ...[
                        _buildMenuTile(
                          icon: Icons.calendar_month_rounded,
                          title: 'Agenda institucional',
                          subtitle: 'Consultar actividades programadas.',
                          route: '/staff/schedule',
                        ),
                      ],

                      const SizedBox(height: 18),

                      const Text(
                        'Próximas actividades',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),

                      const SizedBox(height: 12),

                      _buildUpcomingEvents(),

                      const SizedBox(height: 22),

                      const Center(
                        child: Text(
                          'Instituto Tecnológico de Mérida',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
