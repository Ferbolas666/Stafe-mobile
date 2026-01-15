import 'dart:convert';
import 'package:http/http.dart' as http;

class PostgresService {
  // Singleton
  static final PostgresService _instance = PostgresService._internal();
  factory PostgresService() => _instance;
  PostgresService._internal();

  final String _apiUrl = "https://1bab6a1b0e30.ngrok-free.app/query"; // URL da API Query

  Future<List<Map<String, dynamic>>> executeQuery(String query, [List<dynamic> params = const []]) async {
    final response = await http.post(
      Uri.parse(_apiUrl),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "query": query,
        "params": params,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Erro na API: ${response.statusCode} - ${response.body}');
    }

    final data = jsonDecode(response.body);
    // Garante sempre List<Map<String,dynamic>>
    final List<dynamic> raw = data['data'] ?? [];
    return raw.cast<Map<String, dynamic>>();
  }
}