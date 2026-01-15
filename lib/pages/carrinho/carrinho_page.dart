import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class CarrinhoPage extends StatefulWidget {
  final List<Map<String, dynamic>> itensCarrinho;
  final Function(List<Map<String, dynamic>>) onCarrinhoAtualizado;

  const CarrinhoPage({
    super.key,
    required this.itensCarrinho,
    required this.onCarrinhoAtualizado,
  });

  @override
  State<CarrinhoPage> createState() => _CarrinhoPageState();
}

class _CarrinhoPageState extends State<CarrinhoPage> {
  late List<Map<String, dynamic>> carrinhoItens;

  @override
  void initState() {
    super.initState();
    carrinhoItens = List.from(widget.itensCarrinho);
  }

  double get _valorTotal {
    double total = 0;
    for (var item in carrinhoItens) {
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
    } catch (e) {
      return null;
    }
    return null;
  }

  Widget _buildItemCarrinho(Map<String, dynamic> item) {
    final preco = (item['preco'] ?? 0).toDouble();
    final quantidade = item['quantidade'] ?? 1;
    
    final imagemBytes = _converterImagem(item['imagem_thumb_bytea']);
    
    // VERIFICA OS DADOS QUE VÊM DO PEDIDO_PAGE.DART
    final temLocal = item['local'] != null && item['local'].toString().isNotEmpty;
    final temObservacao = item['observacao'] != null && item['observacao'].toString().isNotEmpty;
    final temDataPedido = item['data_pedido'] != null && item['data_pedido'].toString().isNotEmpty;
    
    // FORMATA DATA SE EXISTIR
    String dataFormatada = '';
    if (temDataPedido) {
      try {
        final data = DateTime.parse(item['data_pedido'].toString());
        dataFormatada = DateFormat('dd/MM/yyyy').format(data);
      } catch (e) {
        dataFormatada = 'Data inválida';
      }
    }
    
    final temDadosCompletos = temLocal && temObservacao && temDataPedido;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: temDadosCompletos ? Colors.green.shade200 : Colors.orange.shade200,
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
                          border: Border.all(color: Colors.grey.shade300, width: 1),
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
                                    _getIconByProductId(item['cod_produto'] ?? 0),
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
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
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
                        
                        // MOSTRA DATA DO PEDIDO
                        if (temDataPedido)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.blue.shade100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.calendar_today, size: 10, color: Colors.blue.shade700),
                                const SizedBox(width: 4),
                                Text(
                                  'Data: $dataFormatada',
                                  style: GoogleFonts.poppins(fontSize: 10, color: Colors.blue.shade800),
                                ),
                              ],
                            ),
                          ),
                        
                        const SizedBox(height: 4),
                        
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: temDadosCompletos ? Colors.green.shade50 : Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: temDadosCompletos ? Colors.green.shade200 : Colors.orange.shade200),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                temDadosCompletos ? Icons.check_circle : Icons.warning_amber,
                                size: 12,
                                color: temDadosCompletos ? Colors.green.shade700 : Colors.orange.shade700,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                temDadosCompletos ? 'Dados completos' : 'Dados pendentes',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: temDadosCompletos ? Colors.green.shade800 : Colors.orange.shade800,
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
            Icon(Icons.info, size: 14, color: Colors.blue.shade700),
            const SizedBox(width: 6),
            Text(
              'Dados do Pedido:', 
              style: GoogleFonts.poppins(
                fontSize: 12, 
                fontWeight: FontWeight.w600, 
                color: Colors.blue.shade900,  // MAIS ESCURO
              )
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (temDataPedido) 
          Text(
            '📅 Data: $dataFormatada', 
            style: GoogleFonts.poppins(
              fontSize: 11, 
              color: Colors.grey.shade900,  // PRETO ESCURO
              fontWeight: FontWeight.w500,
            )
          ),
        if (temLocal) 
          Text(
            '📍 Local: ${item['local']}', 
            style: GoogleFonts.poppins(
              fontSize: 11, 
              color: Colors.grey.shade900,  // PRETO ESCURO
              fontWeight: FontWeight.w500,
            )
          ),
        if (temObservacao) 
          Text(
            '📝 Obs: ${item['observacao']}', 
            style: GoogleFonts.poppins(
              fontSize: 11, 
              color: Colors.grey.shade900,  // PRETO ESCURO
              fontWeight: FontWeight.w500,
            )
          ),
      ],
    ),
  ),
],
              
              const SizedBox(height: 12),
              
              // CONTROLES DE QUANTIDADE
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
                            icon: const Icon(Icons.remove, size: 18, color: Colors.grey),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 40),
                            onPressed: () => _atualizarQuantidade(item['cod_produto'], -1),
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
                            icon: const Icon(Icons.add, size: 18, color: Colors.blue),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 40),
                            onPressed: () => _atualizarQuantidade(item['cod_produto'], 1),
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
      case 0: return Icons.restaurant;
      case 1: return Icons.local_drink;
      case 2: return Icons.local_pizza;
      case 3: return Icons.cake;
      default: return Icons.fastfood;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Meu Carrinho (${carrinhoItens.length})',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 2,
        actions: [
          if (carrinhoItens.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _limparCarrinho,
            ),
        ],
      ),
      backgroundColor: Colors.grey.shade50,
      body: carrinhoItens.isEmpty
          ? _buildCarrinhoVazio()
          : _buildCarrinhoComItens(),
    );
  }

  Widget _buildCarrinhoVazio() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shopping_cart_outlined, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text('Carrinho vazio', style: GoogleFonts.poppins(fontSize: 18, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Text('Adicione produtos para começar', style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade500)),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade600,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            ),
            child: Text('Voltar aos Produtos', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _buildCarrinhoComItens() {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: carrinhoItens.length,
            itemBuilder: (context, index) => _buildItemCarrinho(carrinhoItens[index]),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total:', style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey.shade700)),
                  Text('R\$${_valorTotal.toStringAsFixed(2)}', style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue.shade700)),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _finalizarPedido,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text('Finalizar Pedido', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _atualizarQuantidade(int codProduto, int alteracao) {
    setState(() {
      final index = carrinhoItens.indexWhere((item) => item['cod_produto'] == codProduto);
      if (index != -1) {
        final novaQuantidade = (carrinhoItens[index]['quantidade'] ?? 1) + alteracao;
        if (novaQuantidade <= 0) {
          carrinhoItens.removeAt(index);
        } else {
          carrinhoItens[index]['quantidade'] = novaQuantidade;
        }
        widget.onCarrinhoAtualizado(carrinhoItens);
      }
    });
  }

  void _removerItem(int codProduto) {
    setState(() {
      carrinhoItens.removeWhere((item) => item['cod_produto'] == codProduto);
      widget.onCarrinhoAtualizado(carrinhoItens);
    });
  }

  void _limparCarrinho() {
    setState(() {
      carrinhoItens.clear();
      widget.onCarrinhoAtualizado(carrinhoItens);
    });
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
                    ...itensSemDados.map((item) => Padding(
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
                    )).toList(),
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
  final itensSemDadosConsumo = carrinhoItens.where((item) {
    final temLocal = item['local'] != null && item['local'].toString().isNotEmpty;
    final temObservacao = item['observacao'] != null && item['observacao'].toString().isNotEmpty;
    final temDataPedido = item['data_pedido'] != null && item['data_pedido'].toString().isNotEmpty;
    return !temLocal || !temObservacao || !temDataPedido;
  }).toList();

  if (itensSemDadosConsumo.isNotEmpty) {
    _mostrarAlertaDadosConsumo(itensSemDadosConsumo);
    return;
  }

  try {
    final valorTotal = _valorTotal;
    print('=== INICIANDO VENDA ===');
    print('Total: $valorTotal');

    if (carrinhoItens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Carrinho vazio'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final primeiroItem = carrinhoItens.first;

    DateTime dataPedido;
    try {
      dataPedido = DateTime.parse(primeiroItem['data_pedido'].toString());
    } catch (_) {
      dataPedido = DateTime.now();
    }

    final dataPedidoSql = DateFormat('yyyy-MM-dd').format(dataPedido);

    final vendaResponse = await http.post(
      Uri.parse("https://1bab6a1b0e30.ngrok-free.app/query"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "query": '''
          INSERT INTO vendas (
            cod_cliente,
            cod_usuario,
            data,
            hora,
            valor_total
          ) VALUES (
            1,
            1,
            CURRENT_DATE,
            CURRENT_TIME,
            \$1
          )
          RETURNING cod_venda
        ''',
        "params": [
          valorTotal
        ]
      }),
    );

    print('Resposta VENDA: ${vendaResponse.body}');

    if (vendaResponse.statusCode != 200) {
      throw Exception('Erro na venda: ${vendaResponse.statusCode} - ${vendaResponse.body}');
    }

    final vendaData = jsonDecode(vendaResponse.body);
    final codVenda = vendaData['data'][0]['cod_venda'];
    print('Código VENDA: $codVenda');

    int itensInseridos = 0;

    for (var item in carrinhoItens) {
      final preco = (item['preco'] ?? 0).toDouble();
      final quantidade = item['quantidade'] ?? 1;
      final totalItem = preco * quantidade;
      final codProduto = item['cod_produto'];

      final itemResponse = await http.post(
        Uri.parse("https://1bab6a1b0e30.ngrok-free.app/exec"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "query": '''
            INSERT INTO itens_vendas (
              cod_venda,
              cod_produto,
              qtde,
              valor_unitario,
              valor_total,
              obs_item,
              cancelado,
              data_pedido,
              fazenda,
              local
            ) VALUES (
              \$1,
              \$2,
              \$3,
              \$4,
              \$5,
              \$6,
              'N',
              \$7::date,
              \$8,
              \$9
            )
          ''',
          "params": [
            codVenda,
            codProduto,
            quantidade,
            preco,
            totalItem,
            item['observacao'] ?? '',
            dataPedidoSql,
            item['fazenda'] ?? '',
            item['local'] ?? ''
          ]
        }),
      );

      if (itemResponse.statusCode == 200) {
        final itemData = jsonDecode(itemResponse.body);
        if (itemData['status'] == 'ok') {
          itensInseridos++;
        }
      }
    }

    _limparCarrinho();

    await Future.delayed(const Duration(milliseconds: 100));

    if (mounted) {
      _mostrarDialogoConfirmacao(codVenda, valorTotal, itensInseridos, dataPedido, primeiroItem);
    }

  } catch (e) {
    print('ERRO FINALIZAR PEDIDO: $e');
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Erro ao finalizar: $e'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

void _mostrarDialogoConfirmacao(int codVenda, double valorTotal, int itensInseridos, DateTime dataPedido, Map<String, dynamic> primeiroItem) {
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
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF34D399),
                      Color(0xFF10B981),
                      Color(0xFF047857),
                    ],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10B981).withOpacity(0.4),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.check,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
              
              Text(
                '🎉 Pedido Confirmado!',
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF047857),
                ),
                textAlign: TextAlign.center,
              ),
              
              const SizedBox(height: 8),
              
              Text(
                'Seu pedido foi realizado com sucesso',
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
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFF0FDF4),
                      Color(0xFFECFDF5),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFD1FAE5),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10B981).withOpacity(0.1),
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
                        const Icon(
                          Icons.receipt_long,
                          color: Color(0xFF047857),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'PEDIDO #$codVenda',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF047857),
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Use Wrap em vez de Row para evitar problemas de largura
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
                              value: DateFormat('dd/MM/yyyy').format(dataPedido),
                            ),
                          ],
                        ),
                        
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildInfoItem(
                              icon: Icons.location_on,
                              label: 'Local',
                              value: primeiroItem['local']?.toString().split(',')[0] ?? 'Não informado',
                              maxWidth: 120,
                            ),
                            const SizedBox(height: 12),
                            _buildInfoItem(
                              icon: Icons.attach_money,
                              label: 'Total',
                              value: 'R\$${valorTotal.toStringAsFixed(2)}',
                              isValueBold: true,
                              valueColor: const Color(0xFFDC2626),
                            ),
                          ],
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 16),
                    
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1FAE5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Pagamento Aprovado',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF047857),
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
            Icon(
              icon,
              size: 14,
              color: const Color(0xFF6B7280),
            ),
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