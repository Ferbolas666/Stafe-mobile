import 'package:flutter/material.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class AuthProvider with ChangeNotifier {
  bool _loading = false;
  bool _logado = false;
  String? _tipoUsuario; // 'cliente', 'funcionario' ou 'cozinha'
  String? _erroLogin;
  String? _token;

  // Dados comuns
  int? codUsuario;
  String? usuario;
  bool? ativo;

  // Dados específicos de cliente
  int? codCliente;
  String? verPreco;
  String? acessoApp; // 👈 NOVO CAMPO

  // Dados específicos de funcionário da cozinha
  int? codFuncionario;
  String? nomeFuncionario;

  bool get loading => _loading;
  bool get logado => _logado;
  String? get tipoUsuario => _tipoUsuario;
  String? get erroLogin => _erroLogin;
  String? get verPrecoValue => verPreco;
  String? get nome => _tipoUsuario == 'cliente' ? usuario : nomeFuncionario;
  String? get token => _token;

  bool get podeVerPreco {
    if (_tipoUsuario == 'cozinha') return true;
    return verPreco == '1';
  }

  // ==================== SESSÃO ====================
  Future<void> carregarSessao() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCodUsuario = prefs.getInt('codUsuario');
    if (savedCodUsuario != null) {
      codUsuario = savedCodUsuario;
      codCliente = prefs.getInt('codCliente');
      usuario = prefs.getString('usuario');
      verPreco = prefs.getString('verPreco');
      acessoApp = prefs.getString('acessoApp'); // 👈 RESTAURA
      _tipoUsuario = prefs.getString('tipoUsuario');
      codFuncionario = prefs.getInt('codFuncionario');
      nomeFuncionario = prefs.getString('nomeFuncionario');
      ativo = prefs.getBool('ativo') ?? true;
      _token = prefs.getString('token');
      _logado = true;
      notifyListeners();
      print('✅ Sessão restaurada: $usuario ($_tipoUsuario)');
    }
  }

  Future<void> _salvarSessao() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('codUsuario', codUsuario!);
    if (codCliente != null) await prefs.setInt('codCliente', codCliente!);
    if (usuario != null) await prefs.setString('usuario', usuario!);
    if (verPreco != null) await prefs.setString('verPreco', verPreco!);
    if (acessoApp != null)
      await prefs.setString('acessoApp', acessoApp!); // 👈 SALVA
    if (_tipoUsuario != null)
      await prefs.setString('tipoUsuario', _tipoUsuario!);
    if (codFuncionario != null)
      await prefs.setInt('codFuncionario', codFuncionario!);
    if (nomeFuncionario != null)
      await prefs.setString('nomeFuncionario', nomeFuncionario!);
    if (ativo != null) await prefs.setBool('ativo', ativo!);
    if (_token != null) await prefs.setString('token', _token!);
  }

  void limparErro() {
    _erroLogin = null;
    notifyListeners();
  }

  // ==================== LOGIN CLIENTE ====================
  Future<bool> login(String usuarioInput, String senha) async {
    _loading = true;
    _erroLogin = null;
    notifyListeners();

    try {
      print('🔐 Tentando login: $usuarioInput');
      final data = await ApiService.loginCliente(usuarioInput, senha);
      print('📦 Resposta do login: $data');

      if (data.containsKey('token')) {
        _token = data['token'];

        // Decodifica o token JWT para extrair os dados
        Map<String, dynamic> payload = JwtDecoder.decode(_token!);
        print('📦 Payload do token: $payload');

        // Preenche os dados conforme o payload
        if (payload.containsKey('cod_cliente')) {
          // Cliente comum ou master
          codCliente = payload['cod_cliente'];
          codUsuario = payload['cod_cliente'];
          usuario = payload['usuario'] ?? payload['login'] ?? usuarioInput;
          _tipoUsuario = 'cliente';
          verPreco = payload['ver_preco']?.toString() ?? '1';
          acessoApp =
              payload['acesso_app']?.toString() ??
              'S'; // 👈 EXTRAI OU ASSUME 'S'

          // Valida acesso_app
          if (acessoApp != 'S') {
            _erroLogin = 'Usuário sem permissão de acesso ao aplicativo.';
            return false;
          }
        } else if (payload.containsKey('cod_funcionario')) {
          // Funcionário (não cozinha, talvez?)
          codFuncionario = payload['cod_funcionario'];
          codUsuario = payload['cod_funcionario'];
          usuario = payload['login'] ?? usuarioInput;
          nomeFuncionario = payload['nome'] ?? usuario;
          _tipoUsuario =
              'funcionario'; // ou 'cozinha'? Ajuste conforme necessário
          verPreco = '1'; // funcionário comum pode ou não ver preço
          acessoApp = payload['acesso_app']?.toString() ?? 'S'; // opcional
        } else {
          // Fallback: se não vier nenhum código, assume como cliente
          codUsuario = 0;
          usuario = usuarioInput;
          _tipoUsuario = 'cliente';
          verPreco = '1';
          acessoApp = 'S';
        }

        // Ativo: podemos considerar true se chegou até aqui, ou se o payload tiver um campo 'ativo'
        ativo =
            payload['ativo'] == 'S' ||
            payload['ativo'] == '1' ||
            payload['ativo'] == true ||
            true;

        if (ativo != true) {
          _erroLogin = 'Usuário inativo. Contate o administrador.';
          return false;
        }

        _logado = true;
        await _salvarSessao();

        print('✅ Login bem-sucedido!');
        print('   Código: $codUsuario');
        print('   Usuário: $usuario');
        print('   Tipo: $_tipoUsuario');
        print('   Ver Preço: $verPreco');
        print('   Acesso App: $acessoApp');
        return true;
      } else {
        _erroLogin = data['message'] ?? 'Usuário ou senha inválidos';
        return false;
      }
    } catch (e) {
      debugPrint('❌ Erro login: $e');
      if (e.toString().contains('Conexão') || e.toString().contains('Socket')) {
        _erroLogin = 'Erro de conexão. Verifique sua internet.';
      } else if (e.toString().contains('Timeout')) {
        _erroLogin = 'Tempo limite excedido. Tente novamente.';
      } else {
        _erroLogin = 'Erro ao fazer login. Tente novamente.';
      }
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // ==================== LOGIN COZINHA ====================
  Future<bool> loginCozinha(String loginInput, String senha) async {
    _loading = true;
    _erroLogin = null;
    notifyListeners();

    try {
      print('🔐 Tentando login cozinha: $loginInput');
      final data = await ApiService.loginFuncionario(loginInput, senha);
      print('📦 Resposta do login cozinha: $data');

      if (data.containsKey('token')) {
        _token = data['token'];
        Map<String, dynamic> payload = JwtDecoder.decode(_token!);
        print('📦 Payload do token: $payload');

        if (payload.containsKey('cod_funcionario')) {
          codFuncionario = payload['cod_funcionario'];
          codUsuario = payload['cod_funcionario'];
          nomeFuncionario = payload['nome'] ?? loginInput;
          usuario = payload['login'] ?? loginInput;
          _tipoUsuario = 'cozinha';
          ativo =
              payload['ativo'] == 'S' ||
              payload['ativo'] == '1' ||
              payload['ativo'] == true ||
              true;

          if (ativo != true) {
            _erroLogin = 'Funcionário inativo.';
            return false;
          }

          _logado = true;
          await _salvarSessao();
          print('✅ Login cozinha bem-sucedido!');
          return true;
        } else {
          _erroLogin = 'Token inválido para cozinha';
          return false;
        }
      } else {
        _erroLogin = data['message'] ?? 'Login ou senha inválidos';
        return false;
      }
    } catch (e) {
      debugPrint('❌ Erro login cozinha: $e');
      _erroLogin = 'Erro ao fazer login. Tente novamente.';
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // ==================== LOGOUT ====================
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    _logado = false;
    _tipoUsuario = null;
    _erroLogin = null;
    _token = null;
    codUsuario = null;
    codCliente = null;
    codFuncionario = null;
    usuario = null;
    nomeFuncionario = null;
    ativo = null;
    verPreco = null;
    acessoApp = null;
    notifyListeners();

    print('🚪 Usuário deslogado');
  }

  // Getters auxiliares
  bool get isCliente => _tipoUsuario == 'cliente';
  bool get isCozinha => _tipoUsuario == 'cozinha';
  bool get isFuncionarioNormal => _tipoUsuario == 'funcionario';
  bool get isAtivo => ativo == true;
}
