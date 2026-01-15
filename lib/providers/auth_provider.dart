import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AuthProvider with ChangeNotifier {
  bool _loading = false;
  bool _logado = false;

  int? codUsuario;
  int? codCliente;
  String? usuario; // <-- FALTAVA ISSO

  bool get loading => _loading;
  bool get logado => _logado;

  Future<bool> login(String usuarioInput, String senha) async {
    _loading = true;
    notifyListeners();

    try {
      final data = await ApiService.login(usuarioInput, senha);

      if (data['status'] == 'ok') {
        codUsuario = data['usuario']['cod_usuario'];
        codCliente = data['usuario']['cod_cliente'];
        usuario = data['usuario']['usuario']; // <-- AQUI

        _logado = true;
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('Erro login: $e');
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }
}
