import '../models/models.dart';
import '../utils/incident_api_map.dart';
import 'http_client.dart';

class EvacuationApiService {
  EvacuationApiService({HttpClient? http}) : _http = http ?? HttpClient();

  final HttpClient _http;

  Future<List<EvacCenter>> fetchCenters() async {
    final body = await _http.getJson(
      '/evacuation-centers',
      query: {'page': '1', 'limit': '50'},
    );
    final rows = body['data']['centers'] as List<dynamic>? ?? [];
    return rows.map((row) => mapApiEvacToUi(row as Map<String, dynamic>)).toList();
  }
}
