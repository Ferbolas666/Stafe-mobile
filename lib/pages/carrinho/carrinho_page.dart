import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:app_atendimento/providers/carrinho_provider.dart';
import 'package:app_atendimento/providers/auth_provider.dart';
import 'package:app_atendimento/services/postgres_service.dart';
import 'package:app_atendimento/services/postgres_exec_service.dart';
import 'package:http/http.dart' as http;

class CarrinhoPage extends StatefulWidget {
  const CarrinhoPage({super.key});

  @override
  State<CarrinhoPage> createState() => _CarrinhoPageState();
}

class _CarrinhoPageState extends State<CarrinhoPage> {
  double get _valorTotal {
    final carrinho = context.watch<CarrinhoProvider>();
    double total = 0;
    for (var item in carrinho.itens) {
      total += (item['preco'] ?? 0).toDouble() * (item['quantidade'] ?? 1);
    }
    return total;
  }

  Uint8List? _converterImagem(dynamic imagemData) {
    if (imagemData == null) return null;
    try {
      if (imagemData is String && imagemData.startsWith('\\x')) {
        final hex = imagemData.substring(2);
        final bytes = <int>[];
        for (int i = 0; i < hex.length; i += 2) {
          bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
        }
        return Uint8List.fromList(bytes);
      } else if (imagemData is List<int>) {
        return Uint8List.fromList(imagemData);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Widget _buildItemCarrinho(Map<String, dynamic> item) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final bool podeVerPreco = authProvider.podeVerPreco;

    final preco = (item['preco'] ?? 0).toDouble();
    final quantidade = item['quantidade'] ?? 1;

    final imagemBytes = _converterImagem(item['imagem_thumb_bytea']);

    final temLocal =
        item['local'] != null && item['local'].toString().isNotEmpty;
    final temObservacao =
        item['observacao'] != null && item['observacao'].toString().isNotEmpty;
    final temDataPedido =
        item['data_pedido'] != null &&
        item['data_pedido'].toString().isNotEmpty;

    String dataConsumoFormatada = '';
    if (temDataPedido) {
      try {
        final data = DateTime.parse(item['data_pedido'].toString());
        dataConsumoFormatada = DateFormat('dd/MM/yyyy').format(data);
      } catch (e) {
        dataConsumoFormatada = 'Data inválida';
      }
    }

    final dataVendaFormatada = DateFormat('dd/MM/yyyy').format(DateTime.now());

    final temDadosCompletos = temLocal && temObservacao && temDataPedido;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: temDadosCompletos
                ? Colors.green.shade200
                : Colors.orange.shade200,
            width: temDadosCompletos ? 2 : 1,
          ),
        ),
        color: temDadosCompletos ? Colors.green.shade50 : Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.grey.shade100,
                          border: Border.all(
                            color: Colors.grey.shade300,
                            width: 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: imagemBytes != null && imagemBytes.isNotEmpty
                              ? Image.memory(
                                  imagemBytes,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                )
                              : Center(
                                  child: Icon(
                                    _getIconByProductId(
                                      item['cod_produto'] ?? 0,
                                    ),
                                    size: 40,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                        ),
                      ),
                      if (!temDadosCompletos)
                        Positioned(
                          top: -4,
                          right: -4,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Colors.orange.shade600,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.warning,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(width: 16),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['descricao'] ?? 'Produto',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),

                        const SizedBox(height: 6),

                        Row(
                          children: [
                            if (podeVerPreco)
                              Text(
                                'R\$${preco.toStringAsFixed(2)}',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade700,
                                ),
                              ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Text(
                                'Qtd: $quantidade',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 4),

                        if (temDataPedido)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.blue.shade100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  size: 10,
                                  color: Colors.blue.shade700,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Data: $dataVendaFormatada',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    color: Colors.blue.shade800,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        const SizedBox(height: 4),

                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: temDadosCompletos
                                ? Colors.green.shade50
                                : Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: temDadosCompletos
                                  ? Colors.green.shade200
                                  : Colors.orange.shade200,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                temDadosCompletos
                                    ? Icons.check_circle
                                    : Icons.warning_amber,
                                size: 12,
                                color: temDadosCompletos
                                    ? Colors.green.shade700
                                    : Colors.orange.shade700,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                temDadosCompletos
                                    ? 'Dados completos'
                                    : 'Dados pendentes',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: temDadosCompletos
                                      ? Colors.green.shade800
                                      : Colors.orange.shade800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              if (temLocal || temObservacao || temDataPedido) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.info,
                            size: 14,
                            color: Colors.blue.shade700,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Dados do Pedido:',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.blue.shade900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (temDataPedido)
                        Text(
                          '📅 Data: $dataConsumoFormatada',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey.shade900,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (temLocal)
                        Text(
                          '📍 Local: ${item['local']}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey.shade900,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (temObservacao)
                        Text(
                          '📝 Obs: ${item['observacao']}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey.shade900,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.remove,
                              size: 18,
                              color: Colors.grey,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 40),
                            onPressed: () =>
                                _atualizarQuantidade(item['cod_produto'], -1),
                          ),
                          Container(
                            width: 30,
                            alignment: Alignment.center,
                            child: Text(
                              '$quantidade',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.add,
                              size: 18,
                              color: Colors.blue,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 40),
                            onPressed: () =>
                                _atualizarQuantidade(item['cod_produto'], 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade300),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      color: Colors.red.shade700,
                      onPressed: () => _removerItem(item['cod_produto']),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getIconByProductId(int codProduto) {
    switch (codProduto % 5) {
      case 0:
        return Icons.restaurant;
      case 1:
        return Icons.local_drink;
      case 2:
        return Icons.local_pizza;
      case 3:
        return Icons.cake;
      default:
        return Icons.fastfood;
    }
  }

  @override
  Widget build(BuildContext context) {
    final carrinho = context.watch<CarrinhoProvider>();
    final authProvider = context.watch<AuthProvider>();
    final bool podeVerPreco = authProvider.podeVerPreco;
    final itens = carrinho.itens;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Meu Carrinho (${itens.length})',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 2,
        actions: [
          if (itens.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                carrinho.limparCarrinho();
              },
            ),
        ],
      ),
      backgroundColor: Colors.grey.shade50,
      body: itens.isEmpty
          ? _buildCarrinhoVazio()
          : _buildCarrinhoComItens(podeVerPreco),
    );
  }

  Widget _buildCarrinhoVazio() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_cart_outlined,
            size: 80,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'Carrinho vazio',
            style: GoogleFonts.poppins(
              fontSize: 18,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Adicione produtos para começar',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade600,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            ),
            child: Text(
              'Voltar aos Produtos',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCarrinhoComItens(bool podeVerPreco) {
    final carrinho = context.watch<CarrinhoProvider>();
    final itens = carrinho.itens;

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: itens.length,
            itemBuilder: (context, index) => _buildItemCarrinho(itens[index]),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade300)),
          ),
          child: Column(
            children: [
              if (podeVerPreco) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total:',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    Text(
                      'R\$${carrinho.total.toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _finalizarPedido,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(
                    'Finalizar Pedido',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _atualizarQuantidade(int codProduto, int alteracao) {
    final carrinho = context.read<CarrinhoProvider>();
    final quantidadeAtual = carrinho.quantidadeItem(codProduto);
    final novaQuantidade = quantidadeAtual + alteracao;
    carrinho.atualizarQuantidade(codProduto, novaQuantidade);
  }

  void _removerItem(int codProduto) {
    context.read<CarrinhoProvider>().removerItem(codProduto);
  }

  void _limparCarrinho() {
    context.read<CarrinhoProvider>().limparCarrinho();
  }

  void _mostrarAlertaDadosConsumo(List<Map<String, dynamic>> itensSemDados) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 25,
                spreadRadius: 5,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: const Color(0xFFF59E0B),
                      width: 2,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFD97706),
                      size: 28,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  'Dados Pendentes',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF92400E),
                  ),
                ),

                const SizedBox(height: 8),

                Container(
                  alignment: Alignment.center,
                  child: Text(
                    'Alguns produtos necessitam de informações adicionais',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFFEF3C7),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 16,
                            color: Color(0xFF92400E),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Campos obrigatórios:',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildRequirementItem('📍 Local de entrega'),
                      _buildRequirementItem('📝 Observação'),
                      _buildRequirementItem('📅 Data do pedido'),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Produtos pendentes:',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF92400E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...itensSemDados
                          .map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF59E0B),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      item['descricao'] ?? 'Produto',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        color: const Color(0xFF92400E),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.arrow_back, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Continuar Preenchimento',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRequirementItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const SizedBox(width: 24),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: const Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _finalizarPedido() async {
    final carrinho = context.read<CarrinhoProvider>();
    final itens = carrinho.itens;

    // Validação de dados de consumo (igual)
    final itensSemDadosConsumo = itens.where((item) {
      final temLocal =
          item['local'] != null && item['local'].toString().isNotEmpty;
      final temObservacao =
          item['observacao'] != null &&
          item['observacao'].toString().isNotEmpty;
      final temDataPedido =
          item['data_pedido'] != null &&
          item['data_pedido'].toString().isNotEmpty;
      return !temLocal || !temObservacao || !temDataPedido;
    }).toList();

    if (itensSemDadosConsumo.isNotEmpty) {
      _mostrarAlertaDadosConsumo(itensSemDadosConsumo);
      return;
    }

    if (itens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Carrinho vazio'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final valorTotal = carrinho.total;
      final primeiroItem = itens.first;

      // ========== OBTÉM OS DADOS DO CLIENTE E USUÁRIO ==========
      final codCliente = auth.codCliente ?? 1;
      int codUsuario;

      if (auth.tipoUsuario == 'cliente') {
        try {
          final result = await PostgresService().executeQuery(
            'SELECT cod_usuario FROM usuarios WHERE cod_cliente = \$1 AND usuario = \$2 AND ativo = \'S\' AND acesso_app = \'S\' LIMIT 1',
            [codCliente, auth.usuario],
          );
          if (result.isNotEmpty && result.first['cod_usuario'] != null) {
            codUsuario = result.first['cod_usuario'] as int;
            print('🔍 Cliente $codCliente → usuário encontrado: $codUsuario');
          } else {
            final fallbackResult = await PostgresService().executeQuery(
              'SELECT cod_usuario FROM usuarios WHERE cod_cliente = \$1 AND ativo = \'S\' LIMIT 1',
              [codCliente],
            );
            if (fallbackResult.isNotEmpty) {
              codUsuario = fallbackResult.first['cod_usuario'] as int;
              print(
                '⚠️ Usuário com login ${auth.usuario} não encontrado, usando fallback: $codUsuario',
              );
            } else {
              codUsuario = 1;
              print(
                '⚠️ Nenhum usuário ativo para cliente $codCliente, usando padrão 1',
              );
            }
          }
        } catch (e) {
          print('❌ Erro ao buscar usuário para cliente: $e');
          codUsuario = 1;
        }
      } else {
        codUsuario = auth.codUsuario ?? 1;
        print('🔍 Usuário ${auth.tipoUsuario} → $codUsuario');
      }

      print('🔍 Cliente: $codCliente | Usuário final: $codUsuario');

      // Busca o nome do cliente
      String clienteNome = 'Cliente não informado';
      try {
        final clienteResult = await PostgresService().executeQuery(
          'SELECT nome FROM clientes WHERE cod_cliente = \$1',
          [codCliente],
        );
        if (clienteResult.isNotEmpty) {
          clienteNome =
              clienteResult.first['nome']?.toString() ??
              'Cliente não informado';
        }
      } catch (e) {
        print('❌ Erro ao buscar nome do cliente: $e');
      }

      // ========== INSERE A VENDA ==========
      print(
        '📝 Inserindo venda: cod_cliente=$codCliente, cod_usuario=$codUsuario, valor=$valorTotal',
      );
      final String insertSql = '''
      INSERT INTO vendas (cod_cliente, cod_usuario, data, hora, valor_total)
      VALUES (\$1, \$2, CURRENT_DATE, CURRENT_TIME, \$3)
      RETURNING cod_venda
    ''';
      int codVenda;
      try {
        final vendaResult = await PostgresService().executeQuery(insertSql, [
          codCliente,
          codUsuario,
          valorTotal,
        ]);
        if (vendaResult.isEmpty) {
          final lastInsert = await PostgresService().executeQuery(
            'SELECT cod_venda FROM vendas WHERE cod_cliente = \$1 ORDER BY cod_venda DESC LIMIT 1',
            [codCliente],
          );
          if (lastInsert.isNotEmpty) {
            codVenda = lastInsert.first['cod_venda'];
            print('✅ Última venda do cliente $codCliente: $codVenda');
          } else {
            throw Exception('Falha ao criar venda: nenhum código retornado');
          }
        } else {
          codVenda = vendaResult.first['cod_venda'];
          print('✅ Venda criada com RETURNING, cod_venda = $codVenda');
        }
      } catch (e) {
        print('❌ Erro na execução do INSERT: $e');
        await PostgresExecService().execute(
          'INSERT INTO vendas (cod_cliente, cod_usuario, data, hora, valor_total) VALUES (\$1, \$2, CURRENT_DATE, CURRENT_TIME, \$3)',
          [codCliente, codUsuario, valorTotal],
        );
        final lastValResult = await PostgresService().executeQuery(
          'SELECT lastval() as cod_venda',
          [],
        );
        if (lastValResult.isNotEmpty) {
          codVenda = lastValResult.first['cod_venda'];
          print('✅ Venda criada via fallback, cod_venda = $codVenda');
        } else {
          throw Exception('Falha ao criar venda: fallback também falhou');
        }
      }

      // Buscar compartilhamento uma única vez
      String compartilhamento = '';
      try {
        final result = await PostgresService().executeQuery(
          'SELECT compartilhamento FROM grupo_impressao LIMIT 1',
          [],
        );
        if (result.isNotEmpty) {
          compartilhamento = result.first['compartilhamento']?.toString() ?? '';
        }
      } catch (e) {
        print('❌ Erro ao buscar compartilhamento: $e');
      }

      int itensInseridos = 0;
      int statusPrimeiroItem = 1;

      for (var item in itens) {
        final preco = (item['preco'] ?? 0).toDouble();
        final quantidade = item['quantidade'] ?? 1;
        final totalItem = preco * quantidade;
        final codProduto = item['cod_produto'];

        // Data de consumo
        String dataStr = item['data_pedido'].toString();
        DateTime dataConsumoItem;
        try {
          if (dataStr.contains('/')) {
            final partes = dataStr.split('/');
            if (partes.length == 3) {
              dataConsumoItem = DateTime(
                int.parse(partes[2]),
                int.parse(partes[1]),
                int.parse(partes[0]),
              );
            } else {
              dataConsumoItem = DateTime.parse(dataStr);
            }
          } else {
            dataConsumoItem = DateTime.parse(dataStr);
          }
        } catch (e) {
          dataConsumoItem = DateTime.now();
        }
        final dataConsumoItemSql = DateFormat(
          'yyyy-MM-dd',
        ).format(dataConsumoItem);
        final int statusItem = 1;
        if (item == itens.first) statusPrimeiroItem = statusItem;

        // Obtém os funcionários separados (Campo e Restaurante)
        final nomesCampo = carrinho.getFuncionariosCampoNomes(codProduto);
        final nomesRestaurante = carrinho.getFuncionariosRestauranteNomes(
          codProduto,
        );
        final funcionariosJson = jsonEncode(nomesCampo);
        final funcionariosRestauranteJson = jsonEncode(nomesRestaurante);

        // 🔥 Obtém a justificativa de excesso (se existir)
        final justificativa = carrinho.getJustificativaExcesso(codProduto);

        print(
          '📦 Item: ${item['descricao']} - Data consumo: $dataConsumoItemSql - Status: $statusItem',
        );
        print('👥 Funcionários Campo: $nomesCampo');
        print('👥 Funcionários Restaurante: $nomesRestaurante');
        print('📝 Justificativa: $justificativa');

        // 🔥 INSERE O ITEM COM OS DOIS CAMPOS JSON + JUSTIFICATIVA
        final insertItemResult = await PostgresService().executeQuery(
          '''
        INSERT INTO itens_vendas (
          cod_venda, cod_produto, qtde, valor_unitario, valor_total,
          obs_item, cancelado, data_pedido, fazenda, local, status, hora,
          usuarios_consumo, usuarios_consumo_restaurante, justificativa_excesso
        ) VALUES (
          \$1, \$2, \$3, \$4, \$5, \$6, 'N', \$7::date, \$8, \$9, \$10, CURRENT_TIME,
          \$11::jsonb, \$12::jsonb, \$13
        )
        RETURNING cod_itens_venda
        ''',
          [
            codVenda,
            codProduto,
            quantidade,
            preco,
            totalItem,
            item['observacao'] ?? '',
            dataConsumoItemSql,
            item['fazenda'] ?? '',
            item['local'] ?? '',
            statusItem,
            funcionariosJson,
            funcionariosRestauranteJson,
            justificativa, // 🔥 parâmetro 13
          ],
        );

        if (insertItemResult.isEmpty) {
          throw Exception('Falha ao inserir item: nenhum código retornado');
        }
        final idItemVenda = insertItemResult.first['cod_itens_venda'] as int;
        print('✅ Item inserido com cod_itens_venda: $idItemVenda');

        itensInseridos++;

        // ========== ENVIA PARA O BACKEND (FILA_IMPRESSAO) – conteúdo igual ==========
        try {
          final token = auth.token;
          if (token != null && token.isNotEmpty) {
            const String baseUrl = 'https://santaferefeicoes.com.br/api';
            final usuarioNome = auth.usuario ?? 'Usuário não informado';
            final produtoNome = item['descricao']?.toString().trim() ?? '';
            final localEntrega = item['local']?.toString().trim() ?? '';
            final horarioConsumo =
                item['horario_consumo']?.toString().trim() ?? '';
            final observacao = item['observacao']?.toString().trim() ?? '';
            final dataConsumoFormatada = DateFormat(
              'dd/MM/yyyy',
            ).format(dataConsumoItem);

            String conteudo = '';
            if (compartilhamento.isNotEmpty)
              conteudo += compartilhamento.trim() + '\r\n\r\n';
            conteudo += '========================================\r\n';
            conteudo += '\x1B\x45\x01    Santa Fe Refeicoes\r\n\x1B\x45\x00';
            conteudo += '========================================\r\n\r\n';
            conteudo += dataConsumoFormatada + '\r\n';
            String linhaItem = '$clienteNome - ${quantidade}x $produtoNome';
            if (localEntrega.isNotEmpty) linhaItem += ' - $localEntrega';
            if (observacao.isNotEmpty) linhaItem += ' - Obs: $observacao';
            linhaItem += ' - Usuário: $usuarioNome';
            if (horarioConsumo.isNotEmpty)
              linhaItem += ' - Hora Retirada: $horarioConsumo';
            conteudo += linhaItem + '\r\n';
            conteudo += '----------------------------------------\r\n';
            conteudo += '\r\n================Fim==============\r\n';
            if (!conteudo.endsWith('\r\n')) conteudo += '\r\n';

            final response = await http.post(
              Uri.parse('$baseUrl/smb/print-pedido'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'cod_produto': codProduto,
                'conteudo': conteudo,
                'data_pedido': dataConsumoItemSql,
                'cod_cliente': codCliente,
                'hora_consumo': item['horario_consumo'] ?? '',
                'data_consumo': dataConsumoItemSql,
                'id_item_venda': idItemVenda,
              }),
            );
            if (response.statusCode == 200) {
              print(
                '✅ Item enviado para fila_impressao (cod_produto: $codProduto, id_item_venda: $idItemVenda)',
              );
            } else {
              print(
                '⚠️ Falha no envio: ${response.statusCode} - ${response.body}',
              );
            }
          }
        } catch (e) {
          print('❌ Erro ao enviar para fila_impressao: $e');
        }
      }

      carrinho.limparCarrinho();
      if (!mounted) return;

      DateTime dataPrimeiroItem;
      try {
        String dataStr = primeiroItem['data_pedido'].toString();
        if (dataStr.contains('/')) {
          final partes = dataStr.split('/');
          dataPrimeiroItem = DateTime(
            int.parse(partes[2]),
            int.parse(partes[1]),
            int.parse(partes[0]),
          );
        } else {
          dataPrimeiroItem = DateTime.parse(dataStr);
        }
      } catch (_) {
        dataPrimeiroItem = DateTime.now();
      }

      _mostrarDialogoConfirmacao(
        codVenda,
        valorTotal,
        itensInseridos,
        dataPrimeiroItem,
        primeiroItem,
        status: statusPrimeiroItem,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao finalizar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _mostrarDialogoConfirmacao(
    int codVenda,
    double valorTotal,
    int itensInseridos,
    DateTime dataPedido,
    Map<String, dynamic> primeiroItem, {
    required int status,
  }) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final bool podeVerPreco = authProvider.podeVerPreco;

    final bool isEmProducao = status == 2;

    final Color corPrincipal = isEmProducao
        ? const Color(0xFFF59E0B)
        : const Color(0xFF047857);
    final Color corGradienteInicio = isEmProducao
        ? const Color(0xFFFBBF24)
        : const Color(0xFF34D399);
    final Color corGradienteMeio = isEmProducao
        ? const Color(0xFFF59E0B)
        : const Color(0xFF10B981);
    final Color corGradienteFim = isEmProducao
        ? const Color(0xFFD97706)
        : const Color(0xFF047857);
    final Color corBorda = isEmProducao
        ? const Color(0xFFFDE68A)
        : const Color(0xFFD1FAE5);
    final Color corFundo = isEmProducao
        ? const Color(0xFFFEF3C7)
        : const Color(0xFFECFDF5);
    final Color corTextoStatus = isEmProducao
        ? const Color(0xFF92400E)
        : const Color(0xFF047857);

    final String titulo = isEmProducao
        ? '👨‍🍳 Pedido em Produção!'
        : '🎉 Pedido Confirmado!';
    final String subtitulo = isEmProducao
        ? 'Seu pedido já está sendo preparado'
        : 'Seu pedido foi realizado com sucesso';
    final IconData icone = isEmProducao ? Icons.restaurant : Icons.check;
    final String statusTexto = isEmProducao ? 'Em Produção' : 'Aceito';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: EdgeInsets.zero,
        content: SingleChildScrollView(
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        corGradienteInicio,
                        corGradienteMeio,
                        corGradienteFim,
                      ],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: corPrincipal.withOpacity(0.4),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(icone, size: 40, color: Colors.white),
                  ),
                ),

                const SizedBox(height: 24),

                Text(
                  titulo,
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: corPrincipal,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 8),

                Text(
                  subtitulo,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF6B7280),
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 24),

                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [corFundo.withOpacity(0.5), corFundo],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: corBorda, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: corPrincipal.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.receipt_long,
                            color: corPrincipal,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'PEDIDO #$codVenda',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: corPrincipal,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      Wrap(
                        spacing: 20,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInfoItem(
                                icon: Icons.shopping_bag,
                                label: 'Itens',
                                value: '$itensInseridos',
                              ),
                              const SizedBox(height: 12),
                              _buildInfoItem(
                                icon: Icons.calendar_today,
                                label: 'Data',
                                value: DateFormat(
                                  'dd/MM/yyyy',
                                ).format(dataPedido),
                              ),
                            ],
                          ),

                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInfoItem(
                                icon: Icons.location_on,
                                label: 'Local',
                                value:
                                    primeiroItem['local']?.toString().split(
                                      ',',
                                    )[0] ??
                                    'Não informado',
                                maxWidth: 120,
                              ),
                              if (podeVerPreco) ...[
                                const SizedBox(height: 12),
                                _buildInfoItem(
                                  icon: Icons.attach_money,
                                  label: 'Total',
                                  value: 'R\$${valorTotal.toStringAsFixed(2)}',
                                  isValueBold: true,
                                  valueColor: const Color(0xFFDC2626),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: corFundo,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: corPrincipal,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                statusTexto,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: corTextoStatus,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFFDE68A),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: Color(0xFF92400E),
                        size: 18,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Você receberá uma confirmação por e-mail e poderá acompanhar o status do seu pedido.',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: const Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC3B40),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                      shadowColor: const Color(0xFFDC3B40).withOpacity(0.3),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.done_all, size: 20),
                        const SizedBox(width: 10),
                        Text(
                          'Concluir',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoItem({
    required IconData icon,
    required String label,
    required String value,
    bool isValueBold = false,
    Color valueColor = const Color(0xFF1F2937),
    double maxWidth = double.infinity,
  }) {
    return SizedBox(
      width: maxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: const Color(0xFF6B7280)),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: isValueBold ? FontWeight.w700 : FontWeight.w500,
              color: valueColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
