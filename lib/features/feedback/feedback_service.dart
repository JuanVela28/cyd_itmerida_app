import 'package:supabase_flutter/supabase_flutter.dart';
import 'feedback_model.dart';

/// La autorización definitiva corresponde a las políticas RLS y triggers.
class FeedbackService {
  final _client = Supabase.instance.client;
  static const _fields = 'id, folio, activity_name, department, status';
  String? get userId => _client.auth.currentUser?.id;

  Future<String> role() async {
    final id = userId;
    if (id == null) throw StateError('Sesión no disponible.');
    final row = await _client.from('profiles').select('role, is_active')
        .eq('id', id).single();
    final role = row['role'] as String;
    if (userId != id || row['is_active'] != true ||
        !const ['admin', 'secretary', 'requester'].contains(role)) {
      throw StateError('Sin acceso a feedback.');
    }
    return role;
  }

  /// Lista solicitudes disponibles, incluyendo las que aún no tienen feedback.
  Future<List<FeedbackRequest>> fetchRequests() async {
    final id = userId;
    final currentRole = await role();
    final result = <FeedbackRequest>[];
    const size = 200;
    for (var start = 0; ; start += size) {
      if (userId != id) throw StateError('La sesión cambió.');
      var query = _client.from('requests').select(_fields);
      if (currentRole == 'requester') query = query.eq('requester_id', id!);
      final rows = await query.order('created_at', ascending: false)
          .order('id').range(start, start + size - 1);
      result.addAll(rows.map(FeedbackRequest.fromJson));
      if (rows.length < size) break;
    }
    if (userId != id) throw StateError('La sesión cambió.');
    return result;
  }

  Future<FeedbackRequest> fetchRequest(String requestId) async {
    final id = userId;
    final currentRole = await role();
    var query = _client.from('requests').select(_fields).eq('id', requestId);
    if (currentRole == 'requester') query = query.eq('requester_id', id!);
    final row = await query.single();
    if (userId != id) throw StateError('La sesión cambió.');
    return FeedbackRequest.fromJson(row);
  }

  Future<List<FeedbackMessage>> fetchMessages(String requestId) async {
    final id = userId;
    await role();
    final result = <FeedbackMessage>[];
    const size = 200;
    for (var start = 0; ; start += size) {
      if (userId != id) throw StateError('La sesión cambió.');
      final rows = await _client.from('request_feedback').select()
          .eq('request_id', requestId).order('created_at').order('id')
          .range(start, start + size - 1);
      result.addAll(rows.map(FeedbackMessage.fromJson));
      if (rows.length < size) break;
    }
    if (userId != id) throw StateError('La sesión cambió.');
    return result;
  }

  /// El servidor asigna autor, rol, nombre y fecha.
  Future<void> sendMessage(String requestId, String comment) async {
    final id = userId;
    final currentRole = await role();
    if (currentRole != 'admin' && currentRole != 'secretary') {
      throw StateError('Solo Comunicación y Difusión puede enviar feedback.');
    }
    final text = comment.trim();
    if (text.isEmpty || text.runes.length > 2000) {
      throw ArgumentError('El comentario debe tener de 1 a 2000 caracteres.');
    }
    if (userId != id) throw StateError('La sesión cambió.');
    await _client.from('request_feedback').insert({
      'request_id': requestId, 'comment': text,
    });
  }

  RealtimeChannel subscribe(String requestId, void Function() refresh) =>
      _client.channel('feedback-$requestId-${identityHashCode(this)}')
          .onPostgresChanges(event: PostgresChangeEvent.insert,
            schema: 'public', table: 'request_feedback',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq,
              column: 'request_id', value: requestId),
            callback: (_) => refresh())
          .subscribe();

  Future<void> unsubscribe(RealtimeChannel channel) async {
    await _client.removeChannel(channel);
  }
}
