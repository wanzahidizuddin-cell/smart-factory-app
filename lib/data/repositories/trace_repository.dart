import 'package:smart_factory_qc/data/services/api_service.dart';

class TraceRepository {
  TraceRepository({ApiService? apiService}) : _api = apiService ?? ApiService();

  final ApiService _api;

  Future<List<Map<String, dynamic>>> searchTraceHistory(String query) async {
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty) return const [];

    final result = await _api.fetchTrace(normalizedQuery);
    final deliveries = (result['deliveries'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((row) => <String, dynamic>{
              ...Map<String, dynamic>.from(row),
              'type': 'Delivery',
            })
        .toList();
    final inspections = (result['inspections'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((row) => <String, dynamic>{
              ...Map<String, dynamic>.from(row),
              'type': 'Inspection',
            })
        .toList();
    return <Map<String, dynamic>>[...deliveries, ...inspections];
  }
}
