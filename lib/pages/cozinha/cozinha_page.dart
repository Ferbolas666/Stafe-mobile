// pages/cozinha/cozinha_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import '../../providers/auth_provider.dart';
import '../../core/routes/app_routes.dart';

class CozinhaPage extends StatefulWidget {
  const CozinhaPage({super.key});

  @override
  State<CozinhaPage> createState() => _CozinhaPageState();
}

class _CozinhaPageState extends State<CozinhaPage> {
  List<Map<String, dynamic>> _pedidos = [];
  bool _loading = true;
  int _statusFilter = 2; // 2 = Em Produção por padrão

  final Map<int, String> _statusMap = {
    1: 'Aceito',
    2: 'Em Produção',
    3: 'Finalizado',
  };

  final Map<int, Color> _statusColors = {
    1: Colors.blue,
    2: Colors.orange,
    3: Colors.green,
  };

  @override
  void initState() {
    super.initState();
    _carregarPedidos();
    // Atualizar a cada 30 segundos
    Future.delayed(const Duration(seconds: 30), () {
      if (mounted) _carregarPedidos();
    });
  }

  Future<void> _carregarPedidos() async {
    if (!mounted) return;

    setState(() => _loading = true);

    try {
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "query": '''
            SELECT DISTINCT ON (iv.cod_venda)
              iv.cod_venda,
              iv.status,
              iv.data_pedido,
              iv.local,
              COUNT(iv.cod_itens_venda) as total_itens,
              STRING_AGG(p.nome, ', ') as produtos,
              v.hora
            FROM itens_vendas iv
            JOIN vendas v ON iv.cod_venda = v.cod_venda
            JOIN produtos p ON iv.cod_produto = p.cod_produto
            WHERE iv.cancelado = 'N'
              AND iv.status = \$1
            GROUP BY iv.cod_venda, iv.status, iv.data_pedido, iv.local, v.hora
            ORDER BY iv.cod_venda, iv.data_pedido DESC
          ''',
          "params": [_statusFilter],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _pedidos = List<Map<String, dynamic>>.from(data['data']);
        });
      } else {
        _mostrarErro('Erro ao carregar pedidos: ${response.statusCode}');
      }
    } catch (e) {
      _mostrarErro('Erro de conexão: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _atualizarStatus(int codVenda, int novoStatus) async {
    try {
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/exec"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "query": '''
            UPDATE itens_vendas 
            SET status = \$1
            WHERE cod_venda = \$2
            AND cancelado = 'N'
          ''',
          "params": [novoStatus, codVenda],
        }),
      );

      if (response.statusCode == 200) {
        _mostrarSucesso(
          'Pedido #$codVenda atualizado para ${_statusMap[novoStatus]}',
        );
        _carregarPedidos();
      } else {
        _mostrarErro('Erro ao atualizar status');
      }
    } catch (e) {
      _mostrarErro('Erro: $e');
    }
  }

  Future<void> _verDetalhesPedido(int codVenda) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Pedido #$codVenda - Detalhes'),
        content: FutureBuilder(
          future: _carregarDetalhesPedido(codVenda),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Text('Erro: ${snapshot.error}');
            }

            final itens = snapshot.data as List<Map<String, dynamic>>;

            return SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: itens.length,
                itemBuilder: (context, index) {
                  final item = itens[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.orange.shade100,
                        child: Text(
                          '${item['qtde']}',
                          style: const TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        item['nome'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item['obs_item'] != null &&
                              item['obs_item'].toString().isNotEmpty)
                            Text('Obs: ${item['obs_item']}'),
                          Text('Local: ${item['local']}'),
                        ],
                      ),
                      trailing: Text(
                        'R\$${double.parse(item['valor_total'].toString()).toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _carregarDetalhesPedido(
    int codVenda,
  ) async {
    try {
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "query": '''
            SELECT 
              p.nome,
              iv.qtde,
              iv.valor_unitario,
              iv.valor_total,
              iv.obs_item,
              iv.local
            FROM itens_vendas iv
            JOIN produtos p ON iv.cod_produto = p.cod_produto
            WHERE iv.cod_venda = \$1
              AND iv.cancelado = 'N'
            ORDER BY iv.cod_itens_venda
          ''',
          "params": [codVenda],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['data']);
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  void _mostrarSucesso(String mensagem) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _mostrarErro(String mensagem) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cozinha - Controle de Pedidos'),
        backgroundColor: Colors.orange.shade700,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregarPedidos,
            tooltip: 'Atualizar',
          ),
          PopupMenuButton<int>(
            onSelected: (value) {
              setState(() => _statusFilter = value);
              _carregarPedidos();
            },
            itemBuilder: (context) => _statusMap.entries.map((entry) {
              return PopupMenuItem<int>(
                value: entry.key,
                child: Row(
                  children: [
                    Icon(
                      entry.key == 1
                          ? Icons.access_time
                          : entry.key == 2
                          ? Icons.restaurant
                          : Icons.check_circle,
                      color: _statusColors[entry.key],
                    ),
                    const SizedBox(width: 8),
                    Text(entry.value),
                  ],
                ),
              );
            }).toList(),
            child: const Padding(
              padding: EdgeInsets.all(8.0),
              child: Row(
                children: [
                  Text('Filtrar'),
                  SizedBox(width: 4),
                  Icon(Icons.filter_list),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              authProvider.logout();
              Navigator.pushReplacementNamed(context, AppRoutes.login);
            },
            tooltip: 'Sair',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
          : _pedidos.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.restaurant_menu,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhum pedido ${_statusMap[_statusFilter]!.toLowerCase()}',
                    style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Os pedidos aparecerão aqui automaticamente',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _carregarPedidos,
              color: Colors.orange,
              child: ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: _pedidos.length,
                itemBuilder: (context, index) {
                  final pedido = _pedidos[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 8,
                    ),
                    elevation: 2,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _statusColors[pedido['status']],
                        child: Text(
                          '${pedido['cod_venda']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        'Pedido #${pedido['cod_venda']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            '${pedido['total_itens']} itens • Local: ${pedido['local']}',
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Data: ${pedido['data_pedido']} • Hora: ${pedido['hora']}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          if (pedido['produtos'] != null &&
                              pedido['produtos'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                pedido['produtos'].toString(),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                maxLines: 2,
                              ),
                            ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.visibility, size: 20),
                            onPressed: () =>
                                _verDetalhesPedido(pedido['cod_venda']),
                            tooltip: 'Ver detalhes',
                          ),
                          if (_statusFilter ==
                              1) // Aceito -> pode ir para Produção
                            IconButton(
                              icon: const Icon(Icons.arrow_forward, size: 20),
                              color: Colors.orange,
                              onPressed: () =>
                                  _atualizarStatus(pedido['cod_venda'], 2),
                              tooltip: 'Iniciar produção',
                            ),
                          if (_statusFilter ==
                              2) // Em Produção -> pode Finalizar
                            IconButton(
                              icon: const Icon(Icons.check_circle, size: 20),
                              color: Colors.green,
                              onPressed: () =>
                                  _atualizarStatus(pedido['cod_venda'], 3),
                              tooltip: 'Finalizar pedido',
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _carregarPedidos,
        backgroundColor: Colors.orange.shade700,
        foregroundColor: Colors.white,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
