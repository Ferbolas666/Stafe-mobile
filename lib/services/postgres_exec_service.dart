import 'package:dio/dio.dart';
import 'api_service.dart';

class PostgresExecService {
  static final PostgresExecService _instance = PostgresExecService._internal();
  factory PostgresExecService() => _instance;
  PostgresExecService._internal();

  // Usa a mesma instância do Dio do ApiService (já configurada com baseUrl e interceptador de token)
  final Dio _dio = ApiService.dio;

  Future<void> execute(String query, [List<dynamic> params = const []]) async {
    try {
      // A URL completa será: baseUrl (https://santaferefeicoes.com.br) + '/api/exec'
      final response = await _dio.post(
        '/api/exec', // 👈 Adiciona o prefixo /api
        data: {'query': query, 'params': params},
      );

      if (response.statusCode == 200) {
        final data = response.data;
        if (data['status'] != 'ok') {
          throw Exception('Erro ao executar query: $data');
        }
      } else {
        throw Exception('Erro na API: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na API: ${e.response?.statusCode} - ${e.message}');
    }
  }
}
