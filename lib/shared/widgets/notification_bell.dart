import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../features/notifications/notification_service.dart';

/// Campana reutilizable para los cuatro paneles institucionales.
class NotificationBell extends StatefulWidget {
  final String role;

  const NotificationBell({super.key, required this.role});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell>
    with WidgetsBindingObserver {
  final _supabase = Supabase.instance.client;
  final _service = NotificationService();
  RealtimeChannel? _channel;
  StreamSubscription<void>? _changes;
  Timer? _timer;
  int? _unread;
  int _generation = 0;
  late final String? _userId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _userId = _supabase.auth.currentUser?.id;
    _changes = _service.notificationChanges.listen((_) => _refresh());
    final userId = _userId;
    if (userId != null) {
      _channel = _supabase.channel('notification-bell-$userId-${identityHashCode(this)}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (_) => _refresh(),
          )
          .subscribe();
    }
    // Respaldo cuando Realtime se desconecta o se pierde un evento.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
    _refresh();
  }

  Future<void> _refresh() async {
    final generation = ++_generation;
    if (_userId == null || _supabase.auth.currentUser?.id != _userId) return;
    try {
      final count = await _service.countUnread();
      if (!mounted || generation != _generation ||
          _supabase.auth.currentUser?.id != _userId) {
        return;
      }
      setState(() => _unread = count);
    } catch (error) {
      debugPrint('No se pudo actualizar el contador: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _changes?.cancel();
    final channel = _channel;
    if (channel != null) _supabase.removeChannel(channel);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = _unread ?? 0;
    return IconButton(
      tooltip: count > 0 ? 'Notificaciones: $count sin leer' : 'Notificaciones',
      onPressed: () async {
        await context.push('/${widget.role}/notifications');
        if (mounted) await _refresh();
      },
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: AppColors.secondaryGold,
        textColor: AppColors.primaryGuindaDark,
        label: Text(count > 99 ? '99+' : '$count'),
        child: const Icon(Icons.notifications_none_rounded, color: Colors.white),
      ),
    );
  }
}
