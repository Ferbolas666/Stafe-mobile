import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/routes/app_routes.dart';

class ConfiguracoesPage extends StatefulWidget {
  const ConfiguracoesPage({super.key});

  @override
  State<ConfiguracoesPage> createState() => _ConfiguracoesPageState();
}

class _ConfiguracoesPageState extends State<ConfiguracoesPage> {
  bool notificacoesAtivas = true;
  bool salvarHistorico = true;

  void _logout() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    auth.logout();
    if (mounted) {
      Navigator.pushReplacementNamed(context, AppRoutes.login);
    }
  }

  String _getNomeUsuario(AuthProvider auth) {
    if (auth.isCozinha) {
      return auth.nomeFuncionario ?? 'Cozinheiro';
    } else if (auth.isCliente || auth.isFuncionarioNormal) {
      return auth.usuario ?? 'Usuário';
    }
    return 'Usuário';
  }

  String _getTipoUsuario(AuthProvider auth) {
    if (auth.isCozinha) return 'Cozinha';
    if (auth.isCliente) return 'Cliente';
    if (auth.isFuncionarioNormal) return 'Funcionário';
    return 'Desconhecido';
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: Colors.grey.shade50, // Fundo claro
      appBar: AppBar(
        title: const Text('Configurações'),
        centerTitle: true,
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Sair',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Card com informações do usuário
          Card(
            color: Colors.white, // 👈 Fundo branco forçado
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.deepPurple.shade100,
                    child: Icon(
                      auth.isCozinha ? Icons.restaurant : Icons.person,
                      size: 30,
                      color: Colors.deepPurple,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getNomeUsuario(auth),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87, // 👈 Texto escuro
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tipo: ${_getTipoUsuario(auth)}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        if (auth.usuario != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Login: ${auth.usuario}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          const Text(
            'Preferências',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87, // 👈 Texto escuro
            ),
          ),
          const SizedBox(height: 8),
          Card(
            color: Colors.white, // 👈 Fundo branco forçado
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 2,
            child: Column(
              children: [
                SwitchListTile(
                  value: notificacoesAtivas,
                  onChanged: (val) => setState(() => notificacoesAtivas = val),
                  title: const Text(
                    'Notificações',
                    style: TextStyle(color: Colors.black87),
                  ),
                  subtitle: const Text(
                    'Ative ou desative notificações',
                    style: TextStyle(color: Colors.black54),
                  ),
                  secondary: const Icon(
                    Icons.notifications,
                    color: Colors.deepPurple,
                  ),
                ),
                const Divider(
                  height: 1,
                  color: Colors.black12,
                ), // 👈 Divider mais suave
                SwitchListTile(
                  value: salvarHistorico,
                  onChanged: (val) => setState(() => salvarHistorico = val),
                  title: const Text(
                    'Salvar Histórico',
                    style: TextStyle(color: Colors.black87),
                  ),
                  subtitle: const Text(
                    'Guarda suas últimas ações',
                    style: TextStyle(color: Colors.black54),
                  ),
                  secondary: const Icon(
                    Icons.history,
                    color: Colors.deepPurple,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),

          // Botão de sair em destaque
          ElevatedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.exit_to_app),
            label: const Text('Sair da conta'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
