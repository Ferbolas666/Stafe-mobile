import 'package:dio/dio.dart';

class ApiService {
  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: 'https://1bab6a1b0e30.ngrok-free.app',
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      headers: {
        'Content-Type': 'application/json',
      },
    ),
  );

  static Future<Map<String, dynamic>> login(
    String usuario,
    String senha,
  ) async {
    final response = await dio.post(
      '/auth/login',
      data: {
        'usuario': usuario,
        'senha': senha,
      },
    );

    return response.data;
  }
}
