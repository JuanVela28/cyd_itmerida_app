import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/institutional_logos.dart';

class RequestHistoryScreen extends StatefulWidget {
  const RequestHistoryScreen({super.key});

  @override
  State<RequestHistoryScreen> createState() => _RequestHistoryScreenState();
}

class _RequestHistoryScreenState extends State<RequestHistoryScreen> {
  final _supabase = Supabase.instance.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _history = [];

  bool _isLoading = true;
  String? _error;
  String _search = '';
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Consulta el historial automático almacenado en Supabase.
  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await _supabase
          .from('request_history')
          .select('id, request_id, user_id, action, details, created_at')
          .order('created_at', ascending: false)
          .limit(100);

      if (!mounted) return;

      setState(() {
        _history = (response as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
      });
    } catch (error) {
      debugPrint('Error al consultar historial: $error');

      if (!mounted) return;

      setState(() {
        _error = 'No se pudo cargar el historial.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Map<String, dynamic> _details(Map<String, dynamic> row) {
    final raw = row['details'];

    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }

    return {};
  }

  /// Obtiene el folio de registros nuevos y antiguos.
  String _folio(Map<String, dynamic> row) {
    final details = _details(row);

    final stored = details['folio']?.toString();

    if (stored != null && stored.isNotEmpty) {
      return stored;
    }

    final combined = '${row['action'] ?? ''} ${details['title'] ?? ''}';

    final match = RegExp(
      r'CYD-\d{4}-\d+',
      caseSensitive: false,
    ).firstMatch(combined);

    return match?.group(0) ?? 'Solicitud';
  }

  String _category(String action) {
    final value = action.toLowerCase();

    if (value.contains('creada')) return 'created';

    if (value.contains('agendada') || value.contains('calendario')) {
      return 'scheduled';
    }

    if (value.contains('estado')) return 'status';

    return 'other';
  }

  String _title(String action) {
    switch (_category(action)) {
      case 'created':
        return 'Solicitud creada';
      case 'scheduled':
        return 'Solicitud agendada';
      case 'status':
        return 'Cambio de estado';
      default:
        return action;
    }
  }

  String _statusName(String? status) {
    switch (status) {
      case 'pending':
        return 'Pendiente';
      case 'under_review':
        return 'En revisión';
      case 'completed':
        return 'Atendida';
      case 'rejected':
        return 'Rechazada';
      case 'cancelled':
        return 'Cancelada';
      default:
        return status ?? 'Sin estado';
    }
  }

  String _description(Map<String, dynamic> row) {
    final details = _details(row);

    final previous = details['previous_status']?.toString();
    final next = details['new_status']?.toString();

    if (previous != null && next != null) {
      return '${_statusName(previous)} → ${_statusName(next)}';
    }

    final title = details['title']?.toString();

    if (title != null && title.isNotEmpty) {
      return title;
    }

    if (next != null) {
      return 'Estado: ${_statusName(next)}';
    }

    return row['action']?.toString() ?? '';
  }

  String _formatDate(String? value) {
    if (value == null) return 'Sin fecha';

    final date = DateTime.tryParse(value)?.toLocal();

    if (date == null) return value;

    String two(int number) => number.toString().padLeft(2, '0');

    return '${two(date.day)}/${two(date.month)}/${date.year}'
        ' · ${two(date.hour)}:${two(date.minute)}';
  }

  List<Map<String, dynamic>> get _visibleHistory {
    return _history.where((row) {
      final action = row['action']?.toString() ?? '';
      final category = _category(action);

      if (_filter != 'all' && _filter != category) {
        return false;
      }

      final text = [
        action,
        _folio(row),
        _description(row),
      ].join(' ').toLowerCase();

      return text.contains(_search.toLowerCase().trim());
    }).toList();
  }

  Widget _filterChip(String value, String label) {
    final selected = _filter == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.primaryGuindaLight,
      showCheckmark: false,
      onSelected: (_) {
        setState(() => _filter = value);
      },
      labelStyle: TextStyle(
        color: selected ? AppColors.primaryGuinda : AppColors.textDark,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _historyCard(Map<String, dynamic> row) {
    final action = row['action']?.toString() ?? '';
    final category = _category(action);

    final icon = switch (category) {
      'created' => Icons.note_add_rounded,
      'scheduled' => Icons.event_available_rounded,
      'status' => Icons.sync_alt_rounded,
      _ => Icons.history_rounded,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.primaryGuindaLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primaryGuinda),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _folio(row),
                  style: const TextStyle(
                    color: AppColors.primaryGuinda,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  _title(action),
                  style: const TextStyle(
                    color: AppColors.textDark,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  _description(row),
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 9),

                Text(
                  _formatDate(row['created_at']?.toString()),
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleHistory;

    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 24, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Regresar',
                    onPressed: () => context.pop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppColors.primaryGuinda,
                    ),
                  ),
                  const Expanded(
                    child: Center(
                      child: InstitutionalLogos(
                        height: 44,
                        withBackground: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'REGISTRO INSTITUCIONAL',
                    style: TextStyle(
                      color: AppColors.secondaryGold,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Historial de solicitudes',
                    style: TextStyle(
                      color: AppColors.textDark,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(20),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _search = value);
                },
                decoration: InputDecoration(
                  hintText: 'Buscar por folio o movimiento',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _search = '');
                          },
                          icon: const Icon(Icons.clear_rounded),
                        )
                      : null,
                ),
              ),
            ),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _filterChip('all', 'Todos'),
                  const SizedBox(width: 8),
                  _filterChip('created', 'Creadas'),
                  const SizedBox(width: 8),
                  _filterChip('scheduled', 'Agendadas'),
                  const SizedBox(width: 8),
                  _filterChip('status', 'Estados'),
                ],
              ),
            ),

            const SizedBox(height: 15),

            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryGuinda,
                      ),
                    )
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!),
                          TextButton(
                            onPressed: _loadHistory,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadHistory,
                      color: AppColors.primaryGuinda,
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        itemCount: visible.isEmpty ? 1 : visible.length,
                        itemBuilder: (context, index) {
                          if (visible.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.all(30),
                              child: Center(
                                child: Text(
                                  'No se encontraron movimientos.',
                                  style: TextStyle(color: AppColors.textMuted),
                                ),
                              ),
                            );
                          }

                          return _historyCard(visible[index]);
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
