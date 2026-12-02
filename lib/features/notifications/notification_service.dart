import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class AppNotification {
  final String id;
  final String title;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'].toString(),
      title: json['title']?.toString() ?? 'Aviso',
      message: json['message']?.toString() ?? '',
      isRead: json['is_read'] == true,
      createdAt: DateTime.parse(json['created_at'].toString()).toLocal(),
    );
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() => _instance;

  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _messageSubscription;

  bool _localInitialized = false;
  Future<void>? _localInitialization;
  final _notificationTaps = StreamController<String>.broadcast();
  final _notificationChanges = StreamController<void>.broadcast();

  Stream<String> get notificationTaps => _notificationTaps.stream;
  Stream<void> get notificationChanges => _notificationChanges.stream;

  /// Cuenta todos los avisos pendientes, no solo los 50 de la bandeja.
  Future<int> countUnread() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return 0;
    final result = await _supabase
        .from('notifications')
        .select('id')
        .eq('user_id', userId)
        .eq('is_read', false)
        .count(CountOption.exact);
    return result.count;
  }

  /// Obtiene el aviso que abrió la app desde una notificación local.
  Future<String?> getInitialLocalNotification() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    await initializeLocalNotifications();
    final details = await _localNotifications.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return details?.notificationResponse?.payload;
  }

  Future<void> initializeLocalNotifications() async {
    if (_localInitialized) return;
    final pending = _localInitialization ??= _initializeLocalNotifications();
    try {
      await pending;
    } finally {
      if (identical(_localInitialization, pending)) {
        _localInitialization = null;
      }
    }
  }

  Future<void> _initializeLocalNotifications() async {
    if (_localInitialized) return;

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initializationSettings = InitializationSettings(
      android: androidSettings,
    );

    await _localNotifications.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        final id = response.payload;
        if (id != null && id.isNotEmpty) _notificationTaps.add(id);
      },
    );

    const channel = AndroidNotificationChannel(
      'cyd_notifications',
      'Notificaciones institucionales',
      description: 'Avisos de Comunicación y Difusión.',
      importance: Importance.high,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    _localInitialized = true;
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    if (_supabase.auth.currentUser == null) return;

    final notification = message.notification;

    if (notification == null || !_localInitialized) {
      return;
    }

    const androidDetails = AndroidNotificationDetails(
      'cyd_notifications',
      'Notificaciones institucionales',
      channelDescription: 'Avisos de Comunicación y Difusión.',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    const details = NotificationDetails(android: androidDetails);

    await _localNotifications.show(
      id: notification.hashCode & 0x7fffffff,
      title: notification.title ?? 'CyD ITMérida',
      body: notification.body ?? '',
      notificationDetails: details,
      payload: message.data['notification_id']?.toString(),
    );
  }

  /// Solicita permisos y guarda el token FCM del dispositivo en Supabase
  Future<void> initializeAndSyncToken() async {
    try {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
        return;
      }

      final userId = _supabase.auth.currentUser?.id;

      if (userId == null) return;

      await initializeLocalNotifications();

      await _tokenSubscription?.cancel();
      await _messageSubscription?.cancel();

      final settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        debugPrint('FCM: Permiso de notificaciones no concedido.');
        return;
      }

      if (_supabase.auth.currentUser?.id != userId) return;

      // Se conserva la API de tokens por compatibilidad
      // con la Edge Function actual.
      // ignore: deprecated_member_use
      final token = await _fcm.getToken();

      if (token != null) {
        await _saveToken(userId, token);
      }

      if (_supabase.auth.currentUser?.id != userId) return;

      // Escuchar las renovaciones del token.
      // ignore: deprecated_member_use
      _tokenSubscription = _fcm.onTokenRefresh.listen((newToken) async {
        try {
          await _saveToken(userId, newToken);
        } catch (e) {
          debugPrint('FCM: Error al renovar token: $e');
        }
      });

      // Escuchar notificaciones con la app abierta.
      _messageSubscription = FirebaseMessaging.onMessage.listen((
        message,
      ) async {
        try {
          if (_supabase.auth.currentUser?.id == userId) {
            _notificationChanges.add(null);
            await _showForegroundNotification(message);
          }
        } catch (e) {
          debugPrint('FCM: Error al mostrar notificación: $e');
        }
      });

      debugPrint('FCM: Servicio inicializado correctamente.');
    } catch (e) {
      debugPrint('FCM: Error al inicializar: $e');
    }
  }

  Future<void> _saveToken(String userId, String token) async {
    if (_supabase.auth.currentUser?.id != userId) return;

    await _supabase.rpc('update_my_fcm_token', params: {'p_token': token});

    debugPrint('FCM: Token registrado correctamente.');
  }

  /// Limpia el token al cerrar sesión para no enviar avisos a un dispositivo ajeno
  Future<void> clearToken() async {
    await _tokenSubscription?.cancel();
    await _messageSubscription?.cancel();

    _tokenSubscription = null;
    _messageSubscription = null;

    try {
      final userId = _supabase.auth.currentUser?.id;

      if (userId != null) {
        await _supabase.rpc('update_my_fcm_token', params: {'p_token': null});
      }
    } finally {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        // ignore: deprecated_member_use
        await _fcm.deleteToken();

        if (_localInitialized) {
          await _localNotifications.cancelAll();
        }
      }
    }
  }

  /// Consulta las notificaciones de la bandeja interna del usuario actual
  Future<List<AppNotification>> fetchMyNotifications() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final rows = await _supabase
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50);

    return (rows as List)
        .map((row) => AppNotification.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  /// Marca una notificación como leída
  Future<void> markAsRead(String notificationId) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
    _notificationChanges.add(null);
  }

  /// Marca todas como leídas
  Future<void> markAllAsRead() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
    _notificationChanges.add(null);
  }
  /// Elimina exclusivamente un aviso del usuario autenticado.
  Future<void> deleteNotification(String notificationId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw StateError('No existe una sesión activa.');

    await _supabase
        .from('notifications')
        .delete()
        .eq('user_id', userId)
        .eq('id', notificationId);
    _notificationChanges.add(null);
  }

  /// Elimina todos los avisos propios, incluidos los que no están visibles.
  Future<void> deleteAllNotifications() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw StateError('No existe una sesión activa.');

    await _supabase.from('notifications').delete().eq('user_id', userId);
    _notificationChanges.add(null);
  }
}
