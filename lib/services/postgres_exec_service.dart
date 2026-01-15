import 'dart:convert';
import 'package:http/http.dart' as http;

class PostgresExecService {
  // Singleton
  static final PostgresExecService _instance = PostgresExecService._internal();
  factory PostgresExecService() => _instance;
  PostgresExecService._internal();

  final String _apiUrl = "https://1bab6a1b0e30.ngrok-free.app/exec"; // Rota /exec

  Future<void> execute(String query, [List<dynamic> params = const []]) async {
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
    if (data['status'] != 'ok') {
      throw Exception('Erro ao executar query: $data');
    }
  }
}
