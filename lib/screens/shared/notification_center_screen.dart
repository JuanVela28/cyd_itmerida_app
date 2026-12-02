import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../features/notifications/notification_service.dart';
import '../../shared/widgets/institutional_logos.dart';

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  final _service = NotificationService();
  List<AppNotification> _notifications = [];
  bool _isLoading = true;
  int _unreadCount = 0;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final list = await _service.fetchMyNotifications();
      final count = await _service.countUnread();
      if (!mounted) return;
      setState(() {
        _notifications = list;
        _unreadCount = count;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAllRead() async {
    await _service.markAllAsRead();
    await _loadNotifications();
  }

  Future<void> _deleteNotifications({String? notificationId}) async {
    if (_isDeleting || _isLoading) return;
    final all = notificationId == null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(all ? 'Eliminar todas las notificaciones' : 'Eliminar notificación'),
        content: Text(all
            ? 'Se eliminarán todas tus notificaciones, incluso las que no aparecen en esta lista. Esta acción no se puede deshacer.'
            : 'Esta notificación se eliminará de tu bandeja. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _isDeleting) return;
    setState(() => _isDeleting = true);
    try {
      if (notificationId == null) {
        await _service.deleteAllNotifications();
      } else {
        await _service.deleteNotification(notificationId);
      }
      await _loadNotifications();
    } catch (error) {
      debugPrint('No se pudieron eliminar las notificaciones: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No fue posible eliminar las notificaciones.')),
      );
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} · $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _unreadCount > 0;

    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            InstitutionalPageHeader(
              eyebrow: 'AVISOS DEL SISTEMA',
              title: 'Notificaciones',
              onBack: () => context.pop(),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasUnread)
                    IconButton(
                      tooltip: 'Marcar todas como leídas',
                      onPressed: _isDeleting || _isLoading ? null : _markAllRead,
                      icon: const Icon(Icons.done_all_rounded, color: Colors.white),
                    ),
                  if (_notifications.isNotEmpty)
                    IconButton(
                      tooltip: 'Eliminar todas las notificaciones',
                      onPressed: _isDeleting || _isLoading
                          ? null
                          : () => _deleteNotifications(),
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryGuinda,
                      ),
                    )
                  : _notifications.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            size: 48,
                            color: AppColors.textMuted,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'No tienes notificaciones por el momento.',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryGuinda,
                      onRefresh: _loadNotifications,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                        itemCount: _notifications.length,
                        itemBuilder: (context, index) {
                          final item = _notifications[index];
                          return InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () async {
                              if (!item.isRead && !_isDeleting) {
                                await _service.markAsRead(item.id);
                                _loadNotifications();
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: item.isRead
                                    ? AppColors.surfaceWhite
                                    : AppColors.primaryGuindaLight.withValues(
                                        alpha: 0.45,
                                      ),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: item.isRead
                                      ? AppColors.borderSubtle
                                      : AppColors.primaryGuinda.withValues(
                                          alpha: 0.3,
                                        ),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    item.isRead
                                        ? Icons.notifications_outlined
                                        : Icons.notifications_active_rounded,
                                    color: AppColors.primaryGuinda,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.title,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.message,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _formatDate(item.createdAt),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Eliminar notificación',
                                    onPressed: _isDeleting || _isLoading
                                        ? null
                                        : () => _deleteNotifications(notificationId: item.id),
                                    icon: const Icon(Icons.delete_outline_rounded,
                                        color: AppColors.primaryGuinda),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
