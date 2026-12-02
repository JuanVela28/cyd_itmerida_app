class FeedbackMessage {
  final String id, requestId, authorId, authorRole, authorName, comment;
  final DateTime createdAt;

  const FeedbackMessage({required this.id, required this.requestId,
    required this.authorId, required this.authorRole, required this.authorName,
    required this.comment, required this.createdAt});

  factory FeedbackMessage.fromJson(Map<String, dynamic> json) => FeedbackMessage(
    id: json['id'] as String,
    requestId: json['request_id'] as String,
    authorId: json['author_id'] as String,
    authorRole: json['author_role'] as String,
    authorName: json['author_name'] as String,
    comment: json['comment'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
  );

  String get roleLabel => switch (authorRole) {
    'admin' => 'Administración', 'secretary' => 'Secretaría',
    'requester' => 'Solicitante', _ => 'Usuario',
  };
}

class FeedbackRequest {
  final String id, folio, activityName, department, status;
  const FeedbackRequest({required this.id, required this.folio,
    required this.activityName, required this.department, required this.status});

  factory FeedbackRequest.fromJson(Map<String, dynamic> json) => FeedbackRequest(
    id: json['id'] as String, folio: json['folio']?.toString() ?? 'Solicitud',
    activityName: json['activity_name']?.toString() ?? 'Sin título',
    department: json['department']?.toString() ?? '',
    status: json['status']?.toString() ?? 'pending',
  );

  String get statusLabel => switch (status) {
    'pending' => 'Pendiente', 'under_review' => 'En revisión',
    'completed' => 'Atendida', 'rejected' => 'Rechazada',
    'cancelled' => 'Cancelada', _ => status,
  };
}
