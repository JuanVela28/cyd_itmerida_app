import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../features/feedback/feedback_model.dart';
import '../../features/feedback/feedback_service.dart';
import '../../shared/widgets/feedback_message_bubble.dart';
import '../../shared/widgets/institutional_logos.dart';

class FeedbackConversationScreen extends StatefulWidget {
  final String requestId;
  const FeedbackConversationScreen({super.key, required this.requestId});
  @override
  State<FeedbackConversationScreen> createState() =>
      _FeedbackConversationScreenState();
}

class _FeedbackConversationScreenState extends State<FeedbackConversationScreen>
    with WidgetsBindingObserver {
  final _service = FeedbackService();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  late final String? _userId;
  RealtimeChannel? _channel;
  Timer? _timer;
  FeedbackRequest? _request;
  List<FeedbackMessage> _messages = [];
  String? _role, _error;
  bool _loading = true, _sending = false;
  int _generation = 0;

  bool get _canSend => _role == 'admin' || _role == 'secretary';

  @override
  void initState() {
    super.initState();
    _userId = _service.userId;
    WidgetsBinding.instance.addObserver(this);
    _channel = _service.subscribe(widget.requestId, () => _load());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  /// Recarga el historial completo sin duplicar mensajes por eventos Realtime.
  Future<void> _load() async {
    final generation = ++_generation;
    try {
      if (_userId == null || _service.userId != _userId) {
        throw StateError('Sesión modificada.');
      }
      final role = await _service.role();
      final request = await _service.fetchRequest(widget.requestId);
      final messages = await _service.fetchMessages(widget.requestId);
      if (!mounted || generation != _generation || _service.userId != _userId) {
        return;
      }
      final nearBottom =
          !_scroll.hasClients || _scroll.position.extentAfter < 100;
      setState(() {
        _request = request;
        _role = role;
        _messages = messages;
        _error = null;
        _loading = false;
      });
      if (nearBottom) _scrollToEnd();
    } catch (e) {
      debugPrint('Feedback: $e');
      if (!mounted || generation != _generation) return;
      setState(() {
        _request = null;
        _role = null;
        _messages = [];
        _error = 'No se pudo abrir el historial de feedback. Revisa la conexión y tus permisos.';
        _loading = false;
      });
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (!_canSend || _sending || text.isEmpty || _service.userId != _userId) {
      return;
    }
    if (text.runes.length > 2000) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Máximo 2000 caracteres.')));
      return;
    }
    setState(() => _sending = true);
    try {
      await _service.sendMessage(widget.requestId, text);
      if (!mounted) return;
      _controller.clear();
      await _load();
      _scrollToEnd();
    } catch (e) {
      debugPrint('Feedback: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se confirmó el envío. Revisa el historial antes de reintentar.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    final channel = _channel;
    if (channel != null) unawaited(_service.unsubscribe(channel));
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = _request;
    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            InstitutionalPageHeader(
              eyebrow: 'COMUNICACIÓN Y DIFUSIÓN',
              title: 'Feedback de solicitud',
              onBack: () => context.pop(),
              trailing: IconButton(
                onPressed: _load,
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              ),
            ),
            if (request != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${request.folio} · ${request.statusLabel}',
                      style: const TextStyle(
                        color: AppColors.primaryGuinda,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      request.activityName,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      request.department,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _messages.isEmpty ? 1 : _messages.length,
                        itemBuilder: (context, i) => _messages.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(
                                  child: Text('Aún no hay comentarios.'),
                                ),
                              )
                            : FeedbackMessageBubble(message: _messages[i]),
                      ),
                    ),
            ),
            if (!_loading && _error == null)
              if (_canSend)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          enabled: !_sending,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 2000,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Escribe una observación...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: IconButton.filled(
                          onPressed: _sending ? null : _send,
                          tooltip: 'Enviar comentario',
                          icon: _sending
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded),
                        ),
                      ),
                    ],
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Solo Comunicación y Difusión puede enviar comentarios.',
                    textAlign: TextAlign.center,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
