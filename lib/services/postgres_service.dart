import 'package:dio/dio.dart';
import 'api_service.dart';

class PostgresService {
  static final PostgresService _instance = PostgresService._internal();
  factory PostgresService() => _instance;
  PostgresService._internal();

  final Dio _dio = ApiService.dio; // Usa a mesma instância com token

  Future<List<Map<String, dynamic>>> executeQuery(
    String query, [
    List<dynamic> params = const [],
  ]) async {
    try {
      final response = await _dio.post(
        '/api/query',
        data: {'query': query, 'params': params},
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final List<dynamic> raw = data['data'] ?? [];
        return raw.cast<Map<String, dynamic>>();
      } else {
        throw Exception('Erro na API: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na API: ${e.response?.statusCode} - ${e.message}');
    }
  }
}
