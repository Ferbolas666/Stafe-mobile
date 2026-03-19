import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static late final Dio dio;

  static Future<void> init() async {
    dio = Dio(
      BaseOptions(
        baseUrl: 'https://santaferefeicoes.com.br',
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    // Interceptor para adicionar token automaticamente
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final prefs = await SharedPreferences.getInstance();
          final token = prefs.getString('token');
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
      ),
    );
  }

  // ==================== CLIENTES ====================
  static Future<Map<String, dynamic>> loginCliente(
    String usuario,
    String senha,
  ) async {
    final response = await dio.post(
      '/api/auth/client/login',
      data: {'usuario': usuario, 'senha': senha},
    );
    return response.data;
  }

  // ==================== COZINHA ====================
  static Future<Map<String, dynamic>> loginFuncionario(
    String login,
    String senha,
  ) async {
    final response = await dio.post(
      '/api/auth/login',
      data: {'login': login, 'senha': senha},
    );
    return response.data;
  }
}
