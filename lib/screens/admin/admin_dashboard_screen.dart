import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../features/auth/auth_service.dart';
import '../../features/requests/request_management_service.dart';
import '../../features/schedule/schedule_service.dart';
import '../../shared/models/schedule_event_model.dart';
import '../../shared/widgets/institutional_logos.dart';
import '../../shared/widgets/notification_bell.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _authService = AuthService();
  final _scheduleService = ScheduleService();
  final _requestService = RequestManagementService();

  String _userName = '...';
  bool _isLoading = true;

  int _pendingRequestsCount = 0;
  int _underReviewRequestsCount = 0;
  int _todayEventsCount = 0;
  List<ScheduleEventModel> _upcomingEvents = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  /// Carga y actualiza los indicadores del panel administrativo.
  Future<void> _loadDashboardData() async {
    try {
      final name = await _authService.getCurrentUserName();

      final counts = await Future.wait<int>([
        _requestService.countRequestsByStatus('pending'),
        _requestService.countRequestsByStatus('under_review'),
        _scheduleService.countTodayEvents(),
      ]);

      // Consultar actividades de los próximos 30 días.
      final now = DateTime.now();

      final events = await _scheduleService.getEventsInRange(
        start: now,
        end: now.add(const Duration(days: 30)),
      );

      // Mostrar únicamente actividades futuras (máximo 5).
      final upcoming = events
          .where((event) => !event.startTime.isBefore(now))
          .take(5)
          .toList();

      if (!mounted) return;

      setState(() {
        _userName = name;
        _pendingRequestsCount = counts[0];
        _underReviewRequestsCount = counts[1];
        _todayEventsCount = counts[2];
        _upcomingEvents = upcoming;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error al cargar el panel administrativo: $e');

      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo actualizar el resumen general.'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  Future<void> _navigateAndRefresh(String route, {Object? extra}) async {
    await context.push(route, extra: extra);
    if (!mounted) return;
    await _loadDashboardData();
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
        body: RefreshIndicator(
          color: AppColors.primaryGuinda,
          onRefresh: _loadDashboardData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Cabecera institucional guinda
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(
                    24,
                    MediaQuery.paddingOf(context).top + 20,
                    24,
                    32,
                  ),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.primaryGuinda,
                        AppColors.primaryGuindaDark,
                      ],
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(28),
                      bottomRight: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: InstitutionalLogos(height: 52)),
                          const NotificationBell(role: 'admin'),
                          IconButton(
                            icon: const Icon(
                              Icons.logout_rounded,
                              color: Colors.white,
                            ),
                            tooltip: 'Cerrar sesión',
                            onPressed: () async {
                              await _authService.signOut();
                              if (!context.mounted) return;
                              context.go('/login');
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'PANEL DE ADMINISTRACIÓN',
                        style: TextStyle(
                          color: AppColors.secondaryGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Hola, $_userName',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 2. Tarjetas de resumen rápido
                      const Text(
                        'Resumen general',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _buildStatCard(
                            label: 'Pendientes',
                            value: _isLoading
                                ? '...'
                                : '$_pendingRequestsCount',
                            bgColor: AppColors.statusPendingBg,
                            textColor: AppColors.statusPendingText,
                            onTap: () => _navigateAndRefresh('/admin/requests'),
                          ),
                          const SizedBox(width: 10),
                          _buildStatCard(
                            label: 'En revisión',
                            value: _isLoading
                                ? '...'
                                : '$_underReviewRequestsCount',
                            bgColor: AppColors.statusReviewBg,
                            textColor: AppColors.statusReviewText,
                            onTap: () => _navigateAndRefresh('/admin/requests'),
                          ),
                          const SizedBox(width: 10),
                          _buildStatCard(
                            label: 'Para hoy',
                            value: _isLoading ? '...' : '$_todayEventsCount',
                            bgColor: AppColors.statusDoneBg,
                            textColor: AppColors.statusDoneText,
                            onTap: () => _navigateAndRefresh('/admin/schedule'),
                          ),
                        ],
                      ),

                      const SizedBox(height: 28),

                      // 3. Módulos principales del Admin
                      const Text(
                        'Módulos del sistema',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildMenuTile(
                        icon: Icons.inbox_rounded,
                        title: 'Solicitudes recibidas',
                        subtitle: 'Revisar, aprobar o rechazar trámites',
                        onTap: () => _navigateAndRefresh('/admin/requests'),
                      ),
                      const SizedBox(height: 12),
                      _buildMenuTile(
                        icon: Icons.calendar_month_rounded,
                        title: 'Agenda institucional',
                        subtitle: 'Ver eventos y programaciones de CyD',
                        onTap: () => _navigateAndRefresh('/admin/schedule'),
                      ),
                      const SizedBox(height: 12),
                      _buildMenuTile(
                        icon: Icons.people_alt_rounded,
                        title: 'Gestión de usuarios',
                        subtitle:
                            'Consultar y administrar usuarios institucionales',
                        onTap: () => context.push('/admin/users'),
                      ),
                      const SizedBox(height: 12),
                      _buildMenuTile(
                        icon: Icons.history_rounded,
                        title: 'Historial de movimientos',
                        subtitle:
                            'Consultar el registro de solicitudes y cambios.',
                        onTap: () => context.push('/admin/history'),
                      ),

                      const SizedBox(height: 28),

                      // 4. Próximas actividades (30 días)
                      const Text(
                        'Próximas actividades',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Programación institucional de los próximos días.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 15),

                      _buildUpcomingActivities(),

                      const SizedBox(height: 10),

                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () =>
                              _navigateAndRefresh('/admin/schedule'),
                          icon: const Icon(Icons.calendar_month_rounded),
                          label: const Text('Ver agenda completa'),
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

  /// Muestra las próximas cinco actividades institucionales dentro de los siguientes 30 días.
  Widget _buildUpcomingActivities() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primaryGuinda),
        ),
      );
    }

    if (_upcomingEvents.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.event_available_outlined,
              size: 40,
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

    String formatDate(DateTime date) {
      String two(int value) => value.toString().padLeft(2, '0');

      return '${two(date.day)}/${two(date.month)}/${date.year}'
          ' · ${two(date.hour)}:${two(date.minute)}';
    }

    return Column(
      children: _upcomingEvents.map((event) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _navigateAndRefresh(
                '/admin/schedule',
                extra: event.startTime,
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.primaryGuindaLight,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.event_note_rounded,
                        color: AppColors.primaryGuinda,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.title,
                            style: const TextStyle(
                              color: AppColors.textDark,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatDate(event.startTime),
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          if (event.location != null &&
                              event.location!.trim().isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    event.location!,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.secondaryGold,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required Color bgColor,
    required Color textColor,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: Material(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surfaceWhite,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryGuindaLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.primaryGuinda, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
