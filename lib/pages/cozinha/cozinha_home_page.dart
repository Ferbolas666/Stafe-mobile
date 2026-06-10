// lib/pages/cozinha/cozinha_home_page.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../providers/auth_provider.dart';
import '../../core/routes/app_routes.dart';
import 'dart:typed_data';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import '../../widgets/camera_screen.dart'; // ajuste o caminho
import 'package:intl/intl.dart';
import '../../services/postgres_service.dart';
import '../../services/postgres_exec_service.dart';
import 'package:google_fonts/google_fonts.dart';

class CozinhaHomePage extends StatefulWidget {
  const CozinhaHomePage({super.key});

  @override
  State<CozinhaHomePage> createState() => _CozinhaHomePageState();
}

class _CozinhaHomePageState extends State<CozinhaHomePage> {
  List<Map<String, dynamic>> _pedidos = [];
  Map<int, List<File>> _fotosPorItem = {}; // chave = cod_itens_venda
  bool _loading = true;
  int _statusFilter = 2; // 2 = Em Produção por padrão
  int _selectedIndex = 0; // 0 = Pedidos, 1 = Vendas
  List<Map<String, dynamic>> _filaImpressao = [];
  bool _loadingFila = true;

  // NOVA VARIÁVEIS
  Set<int> _selectedItemsManha = {};
  Set<int> _selectedItemsTarde = {};

  List<Map<String, dynamic>> _historico = [];
  bool _loadingHistorico = true;

  List<Map<String, dynamic>> _clientes = []; // para o filtro
  Map<String, dynamic>? _clienteSelecionado;
  int? _statusSelecionado; // 1, 2 ou 3
  int? _selectedTipo; // null = Todos, 0 = Campo, 1 = Restaurante

  Map<String, dynamic>? _clienteSelecionadoPedidos;
  int? _statusSelecionadoPedidos; // 2, 3 ou null (Todos)

  Future<void> _chamarModalAntesDaCamera(int codItensVenda) async {
    final itensRelacionados = await _buscarItensRelacionados(codItensVenda);
    if (itensRelacionados.isEmpty) {
      _mostrarErro('Nenhum item relacionado encontrado');
      return;
    }
    final selecionados = await _mostrarModalSelecaoItens(itensRelacionados);
    if (selecionados == null || selecionados.isEmpty) {
      print('Cancelado ou nenhum selecionado');
      return; // só sai, sem erro
    }
    _tirarFotoParaMultiplosPedidos(selecionados);
  }

  Future<Map<String, dynamic>?> _buscarItemPorId(int codItensVenda) async {
    print('🔵 _buscarItemPorId chamado para: $codItensVenda');

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final token = auth.token;
    if (token == null) return null;

    final response = await http.post(
      Uri.parse("https://santaferefeicoes.com.br/api/query"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "query": """
        SELECT data_pedido, cod_produto
        FROM itens_vendas
        WHERE cod_itens_venda = \$1
      """,
        "params": [codItensVenda],
      }),
    );

    print('🔵 _buscarItemPorId response status: ${response.statusCode}');
    print('🔵 _buscarItemPorId response body: ${response.body}');

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json['data'] != null && json['data'].isNotEmpty) {
        print('🔵 _buscarItemPorId encontrou: ${json['data'].first}');
        return json['data'].first;
      }
    }
    print('🔴 _buscarItemPorId não encontrou nada');
    return null;
  }

  Future<List<Map<String, dynamic>>> _buscarItensRelacionados(
    int codItensVenda,
  ) async {
    print(
      '🔵 _buscarItensRelacionados chamado para codItensVenda: $codItensVenda',
    );

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final token = auth.token;
    if (token == null) return [];

    final itemAtual = await _buscarItemPorId(codItensVenda);
    if (itemAtual == null) return [];

    final dataPedido = itemAtual['data_pedido'];
    print('🔵 dataPedido: $dataPedido');

    final response = await http.post(
      Uri.parse("https://santaferefeicoes.com.br/api/query"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "query": """
        SELECT cod_itens_venda, cod_produto, qtde, obs_item, data_pedido
        FROM itens_vendas
        WHERE status = 2
          AND data_pedido = \$1
          AND cancelado = 'N'
      """,
        "params": [dataPedido],
      }),
    );

    print('🔵 Resposta status: ${response.statusCode}');
    print('🔵 Resposta body: ${response.body}');

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json['data'] != null) {
        final lista = List<Map<String, dynamic>>.from(json['data']);
        print('🔵 Itens encontrados: ${lista.length}');
        return lista;
      }
    }
    return [];
  }

  Future<List<int>> _mostrarModalSelecaoItens(
    List<Map<String, dynamic>> itens,
  ) async {
    Set<int> selecionados = {};

    // Buscar nomes dos produtos
    Map<int, String> nomesProdutos = {};
    for (var item in itens) {
      final codProduto = item['cod_produto'];
      if (!nomesProdutos.containsKey(codProduto)) {
        final nome = await _buscarNomeProduto(codProduto);
        nomesProdutos[codProduto] = nome;
      }
    }

    return showDialog<List<int>>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final todosSelecionados =
                itens.isNotEmpty &&
                itens.every(
                  (item) => selecionados.contains(item['cod_itens_venda']),
                );

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 4,
              backgroundColor: Colors.white,
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // CABEÇALHO
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.orange.shade100),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.checklist,
                              color: Colors.orange.shade800,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Finalizar Pedidos',
                                  style: TextStyle(
                                    color: Colors.orange.shade800,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Selecione os itens para finalizar',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade100,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${itens.length} itens',
                              style: TextStyle(
                                color: Colors.orange.shade800,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SELECIONAR TODOS
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: InkWell(
                        onTap: () {
                          setStateDialog(() {
                            if (todosSelecionados) {
                              selecionados.clear();
                            } else {
                              selecionados.addAll(
                                itens.map((i) => i['cod_itens_venda'] as int),
                              );
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: todosSelecionados
                                    ? Colors.orange.shade600
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: todosSelecionados
                                      ? Colors.orange.shade600
                                      : Colors.grey.shade400,
                                  width: 2,
                                ),
                              ),
                              child: todosSelecionados
                                  ? Icon(
                                      Icons.check,
                                      size: 18,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Selecionar todos os itens',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ),
                            Text(
                              '${selecionados.length}/${itens.length}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Colors.orange.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // LISTA DE ITENS
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: itens.length,
                          separatorBuilder: (_, __) =>
                              Divider(height: 1, color: Colors.grey.shade100),
                          itemBuilder: (context, index) {
                            final item = itens[index];
                            final cod = item['cod_itens_venda'];
                            final codProduto = item['cod_produto'];
                            final qtde = item['qtde'];
                            final obs = item['obs_item'] ?? '';
                            final nomeProduto =
                                nomesProdutos[codProduto] ?? 'Carregando...';
                            final isSelected = selecionados.contains(cod);

                            return InkWell(
                              onTap: () {
                                setStateDialog(() {
                                  if (isSelected) {
                                    selecionados.remove(cod);
                                  } else {
                                    selecionados.add(cod);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.orange.shade50
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? Colors.orange.shade600
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: isSelected
                                              ? Colors.orange.shade600
                                              : Colors.grey.shade400,
                                          width: 2,
                                        ),
                                      ),
                                      child: isSelected
                                          ? Icon(
                                              Icons.check,
                                              size: 16,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.grey.shade200,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  '#$cod',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.grey.shade700,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                '$qtde x ',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.grey.shade700,
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  nomeProduto,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.grey.shade900,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (obs.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              'Obs: $obs',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey.shade500,
                                                fontStyle: FontStyle.italic,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // BOTÕES
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.grey.shade700,
                              side: BorderSide(color: Colors.grey.shade300),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Cancelar',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: selecionados.isEmpty
                                ? null
                                : () => Navigator.of(
                                    context,
                                  ).pop(selecionados.toList()),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange.shade600,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 2,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_circle, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Finalizar (${selecionados.length})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((value) => value ?? []);
  }

  // Função auxiliar para buscar nome do produto
  Future<String> _buscarNomeProduto(int codProduto) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final token = auth.token;
    if (token == null) return 'Produto #$codProduto';

    try {
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": "SELECT descricao FROM produtos WHERE cod_produto = \$1",
          "params": [codProduto],
        }),
      );

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['data'] != null && json['data'].isNotEmpty) {
          return json['data'].first['descricao'] ?? 'Produto #$codProduto';
        }
      }
    } catch (e) {
      print('Erro ao buscar nome do produto: $e');
    }
    return 'Produto #$codProduto';
  }

  Future<void> _tirarFotoParaMultiplosPedidos(List<int> codigosItens) async {
    final primeiroCodigo = codigosItens.first;

    try {
      await showDialog(
        context: context,
        builder: (_) => CameraScreen(
          onFotoCapturada: (File foto) {
            for (int cod in codigosItens) {
              setState(() {
                _fotosPorItem.putIfAbsent(cod, () => []).add(foto);
              });
            }
            // Após fechar a câmera, exibe o modal de visualização (igual ao original)
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _mostrarModalVisualizacaoMultiplos(codigosItens);
            });
          },
          codItensVenda: primeiroCodigo,
        ),
      );
    } catch (e) {
      _mostrarErro('Erro ao abrir câmera: $e');
    }
  }

  void _mostrarModalVisualizacaoMultiplos(List<int> codigosItens) {
    final primeiroCodigo = codigosItens.first;
    final fotos = _fotosPorItem[primeiroCodigo] ?? [];

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: Container(
                width: double.maxFinite,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Cabeçalho
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '📸 Fotos do pedido (${codigosItens.length} itens)',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              color: Colors.grey.shade600,
                            ),
                            onPressed: () => Navigator.pop(dialogContext),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Grade de miniaturas (igual ao original)
                      if (fotos.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Column(
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 56,
                                color: Colors.grey.shade300,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Nenhuma foto tirada',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: fotos.asMap().entries.map((entry) {
                            int index = entry.key;
                            File foto = entry.value;
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                GestureDetector(
                                  onTap: () async {
                                    final bytes = await foto.readAsBytes();
                                    if (mounted) _mostrarImagemAmpliada(bytes);
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.grey.shade200,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: Image.file(
                                        foto,
                                        width: 100,
                                        height: 100,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: -8,
                                  right: -8,
                                  child: GestureDetector(
                                    onTap: () {
                                      // Remove a foto de todos os itens
                                      for (int cod in codigosItens) {
                                        setState(() {
                                          if (_fotosPorItem[cod] != null &&
                                              index <
                                                  _fotosPorItem[cod]!.length) {
                                            _fotosPorItem[cod]!.removeAt(index);
                                          }
                                        });
                                      }
                                      setStateDialog(() {});
                                      if (_fotosPorItem[primeiroCodigo]!
                                          .isEmpty) {
                                        Navigator.pop(dialogContext);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 24),

                      // Contador
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Text(
                          '${fotos.length} de 3 fotos',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Botões
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                _tirarFotoParaMultiplosPedidos(codigosItens);
                              },
                              icon: const Icon(Icons.camera_alt, size: 18),
                              label: const Text(
                                'TIRAR MAIS',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.orange.shade700,
                                side: BorderSide(
                                  color: Colors.orange.shade700,
                                  width: 1.5,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                minimumSize: const Size(double.infinity, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: fotos.isEmpty
                                  ? null
                                  : () {
                                      Navigator.pop(dialogContext);
                                      _finalizarMultiplosPedidosComFoto(
                                        codigosItens,
                                        fotos,
                                      );
                                    },
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text(
                                'FINALIZAR',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: Colors.grey.shade300,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                minimumSize: const Size(double.infinity, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _finalizarMultiplosPedidosComFoto(
    List<int> codigosItens,
    List<File> fotos,
  ) async {
    String localizacaoTexto = await _obterLocalizacao();

    List<String> imagensBase64 = [];
    for (var foto in fotos) {
      List<int> bytes = await foto.readAsBytes();
      imagensBase64.add(base64Encode(bytes));
    }
    while (imagensBase64.length < 3) imagensBase64.add('');

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final token = auth.token;
    if (token == null) {
      _mostrarErro('Usuário não autenticado');
      return;
    }

    for (int codItensVenda in codigosItens) {
      try {
        final response = await http.post(
          Uri.parse("https://santaferefeicoes.com.br/api/exec"),
          headers: {"Authorization": "Bearer $token"},
          body: jsonEncode({
            "query": """
            UPDATE itens_vendas 
            SET status = 3,
                imagem_pedido = CASE WHEN \$1 != '' THEN decode(\$1, 'base64') ELSE NULL END,
                imagem_pedido_2 = CASE WHEN \$2 != '' THEN decode(\$2, 'base64') ELSE NULL END,
                imagem_pedido_3 = CASE WHEN \$3 != '' THEN decode(\$3, 'base64') ELSE NULL END,
                hora_cozinha = CURRENT_TIMESTAMP,
                local_cozinha = \$4
            WHERE cod_itens_venda = \$5
              AND cancelado = 'N'
          """,
            "params": [
              imagensBase64[0],
              imagensBase64[1],
              imagensBase64[2],
              localizacaoTexto,
              codItensVenda,
            ],
          }),
        );
        if (response.statusCode != 200) {
          print('Erro ao atualizar item $codItensVenda: ${response.body}');
        }
      } catch (e) {
        print('Erro no item $codItensVenda: $e');
      }
    }

    _mostrarSucesso('${codigosItens.length} pedido(s) finalizado(s)!');
    setState(() {
      _statusFilter = 3;
    });
    _carregarPedidos();
  }

  Future<String> _obterLocalizacao() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return 'Permissão negada';
      }
      if (permission == LocationPermission.deniedForever)
        return 'Permissão bloqueada';
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        return await _obterEnderecoFormatado(
          position.latitude,
          position.longitude,
        );
      }
    } catch (e) {}
    return 'Localização indisponível';
  }

  void _mostrarImagemAmpliada(Uint8List imagemBytes) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              panEnabled: true,
              scaleEnabled: true,
              minScale: 0.5,
              maxScale: 4.0,
              child: Center(child: Image.memory(imagemBytes)),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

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

  final ImagePicker _picker = ImagePicker();
  int? _pedidoEmFoto; // talvez não necessário mais, mas mantido

  @override
  void initState() {
    super.initState();
    _carregarPedidos();
    _carregarFilaImpressao(); // <-- ADICIONE ESTA LINHA PARA CARREGAR A FILA DE IMPRESSÃO AO INICIAR
    _carregarHistorico(); // <-- adicionar
    _carregarClientes();
  }

  // Função para formatar a data de ISO para dd/MM/yyyy
  String _formatarData(String dataISO) {
    try {
      String dataStr = dataISO.replaceAll('Z', '');
      List<String> partes = dataStr.split('T');
      if (partes.length < 1) return dataISO;

      List<String> dataPartes = partes[0].split('-');
      if (dataPartes.length != 3) return dataISO;

      return '${dataPartes[2]}/${dataPartes[1]}/${dataPartes[0]}';
    } catch (e) {
      return dataISO;
    }
  }

  List<Map<String, dynamic>> _getHistoricoFiltrado() {
    return _historico.where((item) {
      // Filtro por cliente (já existia)
      if (_clienteSelecionado != null &&
          item['cod_cliente'] != _clienteSelecionado!['cod_cliente']) {
        return false;
      }
      // Filtro por status (já existia)
      if (_statusSelecionado != null && item['status'] != _statusSelecionado) {
        return false;
      }
      // NOVO filtro por tipo (Campo/Restaurante)
      if (_selectedTipo != null) {
        final campoRaw = item['campo_ou_restaurante'];
        final valor = int.tryParse(campoRaw?.toString() ?? '') ?? -1;
        if (valor != _selectedTipo) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _carregarPedidos() async {
    if (!mounted) return;

    setState(() => _loading = true);

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;

      if (token == null || token.isEmpty) {
        if (mounted) {
          _mostrarErro('Sessão expirada. Faça login novamente.');
          Navigator.pushReplacementNamed(context, AppRoutes.login);
        }
        return;
      }

      // Query base: busca apenas status 2 e 3
      String query = '''
      SELECT 
        iv.cod_itens_venda,
        iv.cod_venda,
        iv.cod_produto,
        iv.status,
        iv.data_pedido,
        iv.hora,
        iv.local,
        iv.qtde,
        iv.valor_unitario,
        iv.valor_total,
        iv.obs_item,
        p.descricao as produto_nome,
        c.nome as nome_cliente,
        v.data as data_venda
      FROM itens_vendas iv
      JOIN produtos p ON iv.cod_produto = p.cod_produto
      JOIN vendas v ON iv.cod_venda = v.cod_venda
      JOIN clientes c ON v.cod_cliente = c.cod_cliente
      WHERE iv.cancelado = 'N'
        AND iv.status IN (2, 3)
    ''';
      List<dynamic> params = [];

      // Filtro por cliente (se selecionado)
      if (_clienteSelecionadoPedidos != null) {
        query += ' AND v.cod_cliente = \$${params.length + 1}';
        params.add(_clienteSelecionadoPedidos!['cod_cliente']);
      }

      // Filtro por status (se selecionado)
      if (_statusSelecionadoPedidos != null) {
        query += ' AND iv.status = \$${params.length + 1}';
        params.add(_statusSelecionadoPedidos);
      }

      query += ' ORDER BY iv.data_pedido DESC, iv.cod_itens_venda DESC';

      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({"query": query, "params": params}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _pedidos = List<Map<String, dynamic>>.from(data['data'] ?? []);
        });
      } else if (response.statusCode == 401) {
        if (mounted) {
          _mostrarErro('Sessão inválida. Faça login novamente.');
          authProvider.logout();
          Navigator.pushReplacementNamed(context, AppRoutes.login);
        }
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

  Future<void> _carregarClientes() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null) return;
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": "SELECT cod_cliente, nome FROM clientes ORDER BY nome",
          "params": [],
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _clientes = List<Map<String, dynamic>>.from(data['data'] ?? []);
        });
      }
    } catch (e) {
      print('Erro ao carregar clientes: $e');
    }
  }

  Future<void> _carregarHistorico() async {
    if (!mounted) return;
    setState(() => _loadingHistorico = true);
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null) throw Exception('Usuário não autenticado');
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": '''
          SELECT 
            iv.cod_itens_venda,
            iv.cod_venda,
            iv.cod_produto,
            iv.status,
            iv.data_pedido,
            iv.hora,
            iv.local,
            iv.qtde,
            iv.valor_unitario,
            iv.valor_total,
            iv.obs_item,
            p.descricao as produto_nome,
            p.campo_ou_restaurante,
            c.nome as nome_cliente,
            v.data as data_venda,
            v.cod_cliente
          FROM itens_vendas iv
          JOIN produtos p ON iv.cod_produto = p.cod_produto
          JOIN vendas v ON iv.cod_venda = v.cod_venda
          JOIN clientes c ON v.cod_cliente = c.cod_cliente
          WHERE iv.cancelado = 'N'
            AND iv.status IN (1,2,3)
          ORDER BY iv.data_pedido DESC, iv.cod_itens_venda DESC
        ''',
          "params": [],
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _historico = List<Map<String, dynamic>>.from(data['data'] ?? []);
          _loadingHistorico = false;
        });
      } else {
        throw Exception('Erro ao carregar histórico: ${response.statusCode}');
      }
    } catch (e) {
      print('Erro ao carregar histórico: $e');
      setState(() => _loadingHistorico = false);
    }
  }

  Future<void> _tirarFotoParaPedido(int codItensVenda) async {
    // Verifica limite de 3 fotos por item
    if ((_fotosPorItem[codItensVenda]?.length ?? 0) >= 3) {
      _mostrarSucesso('Limite de 3 fotos atingido para este item');
      return;
    }

    try {
      await showDialog(
        context: context,
        builder: (_) => CameraScreen(
          onFotoCapturada: (File foto) {
            setState(() {
              _fotosPorItem.putIfAbsent(codItensVenda, () => []).add(foto);
            });
            _mostrarSucesso(
              'Foto adicionada (${_fotosPorItem[codItensVenda]!.length}/3)',
            );
            // Após fechar a câmera, exibe o modal de visualização
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _mostrarModalVisualizacao(codItensVenda);
            });
          },
          codItensVenda: codItensVenda,
        ),
      );
    } catch (e) {
      _mostrarErro('Erro ao abrir câmera: $e');
    }
  }

  void _mostrarModalVisualizacao(int codItensVenda) {
    final fotos = _fotosPorItem[codItensVenda] ?? [];

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: Container(
                width: double.maxFinite,
                margin: const EdgeInsets.symmetric(horizontal: 4), // MAIS LARGO
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Cabeçalho
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '📸 Fotos do pedido',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              color: Colors.grey.shade600,
                            ),
                            onPressed: () => Navigator.pop(dialogContext),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Grade de miniaturas (igual ao original)
                      if (fotos.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Column(
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 56,
                                color: Colors.grey.shade300,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Nenhuma foto tirada',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: fotos.asMap().entries.map((entry) {
                            int index = entry.key;
                            File foto = entry.value;
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                GestureDetector(
                                  onTap: () async {
                                    final bytes = await foto.readAsBytes();
                                    if (mounted) _mostrarImagemAmpliada(bytes);
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.grey.shade200,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: Image.file(
                                        foto,
                                        width: 100,
                                        height: 100,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: -8,
                                  right: -8,
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _fotosPorItem[codItensVenda]!.removeAt(
                                          index,
                                        );
                                        fotos.removeAt(index);
                                      });
                                      setStateDialog(() {});
                                      if (_fotosPorItem[codItensVenda]!
                                          .isEmpty) {
                                        Navigator.pop(dialogContext);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 24),

                      // Contador
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Text(
                          '${fotos.length} de 3 fotos',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Botões ajustados para caber "FINALIZAR"
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                _tirarFotoParaPedido(codItensVenda);
                              },
                              icon: const Icon(Icons.camera_alt, size: 18),
                              label: const Text(
                                'TIRAR MAIS',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.orange.shade700,
                                side: BorderSide(
                                  color: Colors.orange.shade700,
                                  width: 1.5,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                minimumSize: const Size(double.infinity, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: fotos.isEmpty
                                  ? null
                                  : () {
                                      Navigator.pop(dialogContext);
                                      _finalizarPedidoComFoto(codItensVenda);
                                    },
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text(
                                'FINALIZAR',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: Colors.grey.shade300,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                minimumSize: const Size(double.infinity, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _mostrarDialogoConfirmacaoFoto(
    int codItensVenda, {
    bool podeAdicionarMais = false,
  }) {
    // Este método parece não estar sendo usado, mas vou mantê-lo como está.
    // Se quiser, pode removê-lo. Por ora, não vou alterar.
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        title: Text(
          'Fotos do Item',
          style: TextStyle(
            color: Colors.grey.shade800,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_fotosPorItem[codItensVenda]?.isNotEmpty ?? false)
              SizedBox(
                height: 80,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _fotosPorItem[codItensVenda]!.length,
                  itemBuilder: (ctx, i) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          _fotosPorItem[codItensVenda]![i],
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 20),
            Text(
              '${_fotosPorItem[codItensVenda]?.length ?? 0} de até 3 fotos tiradas.',
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 8),
            Text(
              'Confirma o envio para finalizar o item?',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
        actions: [
          if (podeAdicionarMais)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _tirarFotoParaPedido(codItensVenda);
              },
              child: const Text('Adicionar mais'),
            ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Não limpa mais a lista global, só remove deste item? Vou deixar sem ação por enquanto.
            },
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _finalizarPedidoComFoto(codItensVenda);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Confirmar e Finalizar'),
          ),
        ],
      ),
    );
  }

  Future<String> _obterEnderecoFormatado(
    double latitude,
    double longitude,
  ) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        latitude,
        longitude,
      );

      if (placemarks.isNotEmpty) {
        final Placemark p = placemarks.first;
        List<String> parts = [];

        if (p.street != null && p.street!.isNotEmpty) {
          parts.add(p.street!);
        }
        if (p.subLocality != null && p.subLocality!.isNotEmpty) {
          parts.add(p.subLocality!);
        }
        if (p.locality != null && p.locality!.isNotEmpty) {
          parts.add(p.locality!);
        }
        if (p.administrativeArea != null && p.administrativeArea!.isNotEmpty) {
          parts.add(p.administrativeArea!);
        }
        if (p.country != null && p.country!.isNotEmpty) {
          parts.add(p.country!);
        }

        if (parts.isNotEmpty) {
          return parts.join(', ');
        }
      }
      return '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';
    } catch (e) {
      return 'Local não identificado';
    }
  }

  Future<void> _finalizarPedidoComFoto(int codItensVenda) async {
    final fotos = _fotosPorItem[codItensVenda];
    if (fotos == null || fotos.isEmpty) {
      _mostrarErro('Nenhuma foto selecionada');
      return;
    }

    String localizacaoTexto = 'Localização indisponível';

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          localizacaoTexto = 'Permissão negada';
        }
      }
      if (permission == LocationPermission.deniedForever) {
        localizacaoTexto = 'Permissão bloqueada permanentemente';
      }

      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        localizacaoTexto = await _obterEnderecoFormatado(
          position.latitude,
          position.longitude,
        );
      }
    } catch (e) {
      localizacaoTexto = 'Erro na localização';
    }

    List<String> imagensBase64 = [];
    for (var foto in fotos) {
      List<int> bytes = await foto.readAsBytes();
      imagensBase64.add(base64Encode(bytes));
    }
    while (imagensBase64.length < 3) imagensBase64.add('');

    // Obter token do AuthProvider
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) {
      _mostrarErro('Usuário não autenticado');
      return;
    }

    try {
      final response = await http
          .post(
            Uri.parse("https://santaferefeicoes.com.br/api/exec"),
            headers: {
              "Content-Type": "application/json",
              "Authorization": "Bearer $token",
            },
            body: jsonEncode({
              "query": '''
              UPDATE itens_vendas 
              SET status = \$1,
                  imagem_pedido = CASE WHEN \$2 != '' THEN decode(\$2, 'base64') ELSE NULL END,
                  imagem_pedido_2 = CASE WHEN \$3 != '' THEN decode(\$3, 'base64') ELSE NULL END,
                  imagem_pedido_3 = CASE WHEN \$4 != '' THEN decode(\$4, 'base64') ELSE NULL END,
                  hora_cozinha = CURRENT_TIMESTAMP,
                  local_cozinha = \$5
              WHERE cod_itens_venda = \$6
                AND cancelado = 'N'
            ''',
              "params": [
                3,
                imagensBase64[0],
                imagensBase64[1],
                imagensBase64[2],
                localizacaoTexto,
                codItensVenda,
              ],
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        _mostrarSucesso(
          'Item #$codItensVenda finalizado com ${fotos.length} foto(s)!',
        );
        setState(() {
          _fotosPorItem.remove(codItensVenda); // limpa as fotos deste item
          _statusFilter = 3; // muda para o status "Finalizado"
        });
        _carregarPedidos();
      } else {
        _mostrarErro('Erro ao finalizar item: ${response.body}');
      }
    } on TimeoutException catch (_) {
      _mostrarErro('Tempo esgotado. Tente novamente.');
    } catch (e) {
      _mostrarErro('Erro: $e');
    }
  }

  Future<void> _atualizarStatus(int codItensVenda, int novoStatus) async {
    print(
      '🔵 _atualizarStatus chamado: cod=$codItensVenda, novoStatus=$novoStatus',
    );

    if (novoStatus == 3) {
      print('🔵 Entrou no if novoStatus == 3');
      final itensRelacionados = await _buscarItensRelacionados(codItensVenda);
      print('🔵 Itens relacionados encontrados: ${itensRelacionados.length}');
      if (itensRelacionados.isEmpty) {
        _mostrarErro('Nenhum item relacionado encontrado para finalizar.');
        return;
      }
      final List<int> selecionados = await _mostrarModalSelecaoItens(
        itensRelacionados,
      );
      print('🔵 Itens selecionados: $selecionados');
      if (selecionados.isEmpty) return;
      _tirarFotoParaMultiplosPedidos(selecionados);
      return;
    }

    // Para outros status (1, 2) mantém o comportamento original
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null) {
        _mostrarErro('Usuário não autenticado');
        return;
      }

      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/exec"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": '''
          UPDATE itens_vendas 
          SET status = \$1
          WHERE cod_itens_venda = \$2
            AND cancelado = 'N'
        ''',
          "params": [novoStatus, codItensVenda],
        }),
      );

      if (response.statusCode == 200) {
        _mostrarSucesso(
          'Item #$codItensVenda atualizado para ${_statusMap[novoStatus]}',
        );
        setState(() {
          _statusFilter = novoStatus;
        });
        _carregarPedidos();
      } else {
        _mostrarErro('Erro ao atualizar status: ${response.body}');
      }
    } catch (e) {
      _mostrarErro('Erro: $e');
    }
  }

  String _formatarHora(dynamic hora) {
    if (hora == null) return '';

    try {
      if (hora is Map && hora.containsKey('Microseconds')) {
        int micros = hora['Microseconds'] is int
            ? hora['Microseconds']
            : int.tryParse(hora['Microseconds'].toString()) ?? 0;
        int totalSegundos = (micros / 1000000).floor();
        int horas = (totalSegundos / 3600).floor();
        int minutos = ((totalSegundos % 3600) / 60).floor();
        int segundos = totalSegundos % 60;
        return '${horas.toString().padLeft(2, '0')}:${minutos.toString().padLeft(2, '0')}:${segundos.toString().padLeft(2, '0')}';
      }

      if (hora is String) {
        String semFracao = hora.contains('.') ? hora.split('.').first : hora;
        if (semFracao.length >= 8) {
          return semFracao.substring(0, 8);
        }
        if (semFracao.length == 5) {
          return '$semFracao:00';
        }
        return semFracao;
      }

      return hora.toString();
    } catch (e) {
      print('Erro ao formatar hora: $e');
      return '';
    }
  }

  Future<void> _verDetalhesPedido(int codVenda, int codItensVenda) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        contentPadding: const EdgeInsets.all(0),
        content: FutureBuilder(
          future: _carregarDetalhesPedido(codItensVenda),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                padding: const EdgeInsets.all(40),
                child: const Center(
                  child: CircularProgressIndicator(color: Colors.orange),
                ),
              );
            }
            if (snapshot.hasError) {
              return Container(
                padding: const EdgeInsets.all(20),
                child: Text('Erro: ${snapshot.error}'),
              );
            }

            final itens = snapshot.data as List<Map<String, dynamic>>;
            if (itens.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                child: const Center(child: Text('Item não encontrado')),
              );
            }

            final item = itens.first;
            final nomeProduto =
                item['descricao'] ?? 'Produto #${item['cod_produto']}';
            final nomeCliente = item['nome_cliente'] ?? 'Cliente não informado';

            final List<String> imagens = [];
            if (item['imagem_pedido'] != null)
              imagens.add(item['imagem_pedido']);
            if (item['imagem_pedido_2'] != null)
              imagens.add(item['imagem_pedido_2']);
            if (item['imagem_pedido_3'] != null)
              imagens.add(item['imagem_pedido_3']);
            final hasImage = imagens.isNotEmpty;

            return SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Item #${item['cod_itens_venda']} (Pedido #${item['cod_venda']})',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.black87,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _statusColors[item['status']]
                                    ?.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _statusMap[item['status']]!,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _statusColors[item['status']],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          nomeProduto,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Cliente: $nomeCliente',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black87,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (item['local'] != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Local: ${item['local']}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                        if (hasImage) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.camera_alt,
                                  size: 16,
                                  color: Colors.green.shade700,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${imagens.length} foto(s) disponível(is)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.green.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (hasImage) ...[
                    Container(
                      height: 200,
                      margin: const EdgeInsets.only(top: 16),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: imagens.length,
                        itemBuilder: (ctx, index) {
                          return FutureBuilder<Uint8List>(
                            future: _decodeBase64Image(imagens[index]),
                            builder: (ctx, snap) {
                              if (snap.connectionState ==
                                  ConnectionState.waiting) {
                                return Container(
                                  width: 200,
                                  height: 200,
                                  margin: EdgeInsets.only(
                                    right: 8,
                                    left: index == 0 ? 16 : 0,
                                  ),
                                  color: Colors.grey.shade100,
                                  child: const Center(
                                    child: CircularProgressIndicator(
                                      color: Colors.orange,
                                    ),
                                  ),
                                );
                              }
                              if (snap.hasData &&
                                  snap.data != null &&
                                  snap.data!.isNotEmpty) {
                                return GestureDetector(
                                  onTap: () =>
                                      _mostrarImagemAmpliada(snap.data!),
                                  child: Container(
                                    width: 200,
                                    height: 200,
                                    margin: EdgeInsets.only(
                                      right: 8,
                                      left: index == 0 ? 16 : 0,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      image: DecorationImage(
                                        image: MemoryImage(snap.data!),
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              return Container(
                                width: 200,
                                height: 200,
                                margin: EdgeInsets.only(
                                  right: 8,
                                  left: index == 0 ? 16 : 0,
                                ),
                                color: Colors.grey.shade200,
                                child: const Center(
                                  child: Icon(
                                    Icons.broken_image,
                                    color: Colors.grey,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (item['hora_cozinha'] != null)
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.access_time,
                              size: 18,
                              color: Colors.blue.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Finalizado às: ${_formatarHora(item['hora_cozinha'])}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.blue.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 8),

                    if (item['local_cozinha'] != null &&
                        item['local_cozinha'].toString().isNotEmpty)
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.location_on,
                              size: 18,
                              color: Colors.green.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Local: ${item['local_cozinha']}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.green.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],

                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Detalhes do Item',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade100,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${item['qtde']}x',
                                        style: const TextStyle(
                                          color: Colors.orange,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['descricao'] ??
                                              'Produto #${item['cod_produto']}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        if (item['obs_item'] != null &&
                                            item['obs_item']
                                                .toString()
                                                .isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              'Obs: ${item['obs_item']}',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Colors.black87,
                                                fontStyle: FontStyle.italic,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'R\$${(double.tryParse(item['valor_unitario'].toString()) ?? 0).toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      Text(
                                        'R\$${(double.tryParse(item['valor_total'].toString()) ?? 0).toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: Colors.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: Colors.orange),
            child: const Text(
              'FECHAR',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
        actionsPadding: const EdgeInsets.only(bottom: 16, right: 16),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _carregarGrupos() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;

    if (token == null || token.isEmpty) {
      throw Exception('Usuário não autenticado');
    }

    final response = await http.post(
      Uri.parse("https://santaferefeicoes.com.br/api/query"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "query": '''
        SELECT cod_grupo, descricao FROM grupos ORDER BY cod_grupo
      ''',
        "params": [],
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Erro ao carregar grupos: ${response.statusCode}');
    }

    final data = jsonDecode(response.body);
    return List<Map<String, dynamic>>.from(data['data'] ?? []);
  }

  Future<List<Map<String, dynamic>>> _carregarProdutosPorGrupo(
    int codGrupo,
  ) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null || token.isEmpty) {
      throw Exception('Usuário não autenticado');
    }
    final response = await http.post(
      Uri.parse("https://santaferefeicoes.com.br/api/query"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "query": '''
        SELECT cod_produto, descricao, preco, imagem_thumb_bytea
        FROM produtos
        WHERE cod_grupo = \$1
        ORDER BY descricao
      ''',
        "params": [codGrupo],
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Erro ao carregar produtos: ${response.statusCode}');
    }
    final data = jsonDecode(response.body);
    return List<Map<String, dynamic>>.from(data['data'] ?? []);
  }

  Future<List<Map<String, dynamic>>> _carregarDetalhesPedido(
    int codItensVenda,
  ) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null) {
        _mostrarErro('Usuário não autenticado');
        return [];
      }

      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": '''
          SELECT 
            iv.cod_itens_venda,
            iv.cod_venda,
            iv.cod_produto,
            p.descricao,
            iv.qtde,
            iv.valor_unitario,
            iv.valor_total,
            iv.obs_item,
            iv.local,
            iv.status,
            iv.imagem_pedido,
            iv.imagem_pedido_2,
            iv.imagem_pedido_3,
            iv.hora_cozinha,
            iv.local_cozinha,
            c.nome as nome_cliente
          FROM itens_vendas iv
          JOIN produtos p ON iv.cod_produto = p.cod_produto
          JOIN vendas v ON iv.cod_venda = v.cod_venda
          JOIN clientes c ON v.cod_cliente = c.cod_cliente
          WHERE iv.cod_itens_venda = \$1
            AND iv.cancelado = 'N'
        ''',
          "params": [codItensVenda],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['data'] ?? []);
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<Uint8List> _decodeBase64Image(String base64String) async {
    try {
      final cleanBase64 = base64String.contains(',')
          ? base64String.split(',').last
          : base64String;
      return base64Decode(cleanBase64);
    } catch (e) {
      return Uint8List(0);
    }
  }

  double _calcularTotalPedido(List<Map<String, dynamic>> itens) {
    double total = 0;
    for (var item in itens) {
      final valorStr = item['valor_total'].toString();
      final valor = double.tryParse(valorStr) ?? 0;
      total += valor;
    }
    return total;
  }

  int _calcularTotalQuantidade(List<Map<String, dynamic>> itens) {
    int total = 0;
    for (var item in itens) {
      final qtdeStr = item['qtde'].toString();
      final qtdeDouble = double.tryParse(qtdeStr) ?? 0;
      total += qtdeDouble.toInt();
    }
    return total;
  }

  void _mostrarSucesso(String mensagem) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 3),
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

  Widget _buildVendasContent() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _carregarGrupos(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.orange),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  'Erro ao carregar grupos:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black87),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => setState(() {}), // recarrega
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade700,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          );
        }

        final grupos = snapshot.data!;

        if (grupos.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.group_off, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'Nenhum grupo cadastrado',
                  style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: grupos.length,
          itemBuilder: (context, index) {
            final grupo = grupos[index];
            final codGrupo = grupo['cod_grupo'];
            final descricao = grupo['descricao'];

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade200, width: 1),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.orange.shade100,
                  child: Text(
                    codGrupo.toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.orange,
                    ),
                  ),
                ),
                title: Text(
                  descricao ?? 'Grupo $codGrupo',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
                trailing: const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: Colors.grey,
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GrupoProdutosPage(
                        codGrupo: codGrupo,
                        nomeGrupo: descricao ?? 'Grupo $codGrupo',
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildClienteFilter() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Cliente',
          labelStyle: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<Map<String, dynamic>>(
            value: _clienteSelecionado,
            hint: const Text('Todos', style: TextStyle(color: Colors.black54)),
            isExpanded: true,
            icon: const Icon(Icons.arrow_drop_down, color: Colors.black54),
            dropdownColor: Colors.white,
            style: const TextStyle(color: Colors.black87, fontSize: 14),
            items: [
              const DropdownMenuItem<Map<String, dynamic>>(
                value: null,
                child: Text('Todos', style: TextStyle(color: Colors.black87)),
              ),
              ..._clientes.map((cliente) {
                return DropdownMenuItem<Map<String, dynamic>>(
                  value: cliente,
                  child: Text(
                    cliente['nome'] ?? 'Cliente #${cliente['cod_cliente']}',
                    style: const TextStyle(color: Colors.black87),
                  ),
                );
              }).toList(),
            ],
            onChanged: (value) {
              setState(() => _clienteSelecionado = value);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatusFilter() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Status',
          labelStyle: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int?>(
            value: _statusSelecionado,
            hint: const Text('Todos', style: TextStyle(color: Colors.black54)),
            isExpanded: true,
            icon: const Icon(Icons.arrow_drop_down, color: Colors.black54),
            dropdownColor: Colors.white,
            style: const TextStyle(color: Colors.black87, fontSize: 14),
            items: const [
              DropdownMenuItem<int?>(
                value: null,
                child: Text('Todos', style: TextStyle(color: Colors.black87)),
              ),
              DropdownMenuItem<int?>(
                value: 1,
                child: Text('Aceito', style: TextStyle(color: Colors.black87)),
              ),
              DropdownMenuItem<int?>(
                value: 2,
                child: Text(
                  'Em Produção',
                  style: TextStyle(color: Colors.black87),
                ),
              ),
              DropdownMenuItem<int?>(
                value: 3,
                child: Text(
                  'Finalizado',
                  style: TextStyle(color: Colors.black87),
                ),
              ),
            ],
            onChanged: (value) {
              setState(() => _statusSelecionado = value);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildClienteFilterPedidos() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Cliente',
          labelStyle: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<Map<String, dynamic>>(
            value: _clienteSelecionadoPedidos,
            hint: const Text('Todos', style: TextStyle(color: Colors.black54)),
            isExpanded: true,
            icon: const Icon(Icons.arrow_drop_down, color: Colors.black54),
            dropdownColor: Colors.white,
            style: const TextStyle(color: Colors.black87, fontSize: 14),
            items: [
              const DropdownMenuItem<Map<String, dynamic>>(
                value: null,
                child: Text('Todos', style: TextStyle(color: Colors.black87)),
              ),
              ..._clientes.map((cliente) {
                return DropdownMenuItem<Map<String, dynamic>>(
                  value: cliente,
                  child: Text(
                    cliente['nome'] ?? 'Cliente #${cliente['cod_cliente']}',
                    style: const TextStyle(color: Colors.black87),
                  ),
                );
              }).toList(),
            ],
            onChanged: (value) {
              setState(() => _clienteSelecionadoPedidos = value);
              _carregarPedidos(); // recarrega com o filtro
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatusFilterPedidos() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Status',
          labelStyle: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int?>(
            value: _statusSelecionadoPedidos,
            hint: const Text('Todos', style: TextStyle(color: Colors.black54)),
            isExpanded: true,
            icon: const Icon(Icons.arrow_drop_down, color: Colors.black54),
            dropdownColor: Colors.white,
            style: const TextStyle(color: Colors.black87, fontSize: 14),
            items: const [
              DropdownMenuItem<int?>(
                value: null,
                child: Text('Todos', style: TextStyle(color: Colors.black87)),
              ),
              DropdownMenuItem<int?>(
                value: 2,
                child: Text(
                  'Em Produção',
                  style: TextStyle(color: Colors.black87),
                ),
              ),
              DropdownMenuItem<int?>(
                value: 3,
                child: Text(
                  'Finalizado',
                  style: TextStyle(color: Colors.black87),
                ),
              ),
            ],
            onChanged: (value) {
              setState(() => _statusSelecionadoPedidos = value);
              _carregarPedidos(); // recarrega com o filtro
            },
          ),
        ),
      ),
    );
  }

  /// Exibe um modal bonito com todos os detalhes do item
  void _mostrarModalDetalhes(Map<String, dynamic> item) {
    final codItensVenda = item['cod_itens_venda'] as int;
    final cliente = item['nome_cliente'] ?? 'Cliente';
    final produto = item['produto_nome'] ?? 'Produto';
    final quantidade = item['qtde'] ?? 1;
    final dataVenda = item['data_venda']?.toString() ?? '';
    final dataConsumo = item['data_pedido']?.toString() ?? '';
    final horaRaw = item['hora'];
    final local = item['local'] ?? '';
    final observacao = item['obs_item'] ?? '';
    final status = item['status'] as int;
    final statusNome = _statusMap[status] ?? 'Desconhecido';
    final horaFormatada = _formatarHora(horaRaw);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.orange.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Cabeçalho laranja estiloso
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.orange,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 20,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.receipt_long,
                      color: Colors.white,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Detalhes – Item #$codItensVenda',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    // Badge de status
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        statusNome,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Corpo com os detalhes
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _linhaDetalheBonita('Cliente', cliente.toString()),
                      _linhaDetalheBonita('Produto', produto.toString()),
                      _linhaDetalheBonita('Quantidade', quantidade.toString()),
                      _linhaDetalheBonita(
                        'Data da venda',
                        _formatarData(dataVenda),
                      ),
                      _linhaDetalheBonita(
                        'Data consumo',
                        '${_formatarData(dataConsumo)}${horaFormatada.isNotEmpty ? ' às $horaFormatada' : ''}',
                      ),
                      if (local.isNotEmpty)
                        _linhaDetalheBonita('Local de entrega', local),
                      if (observacao.isNotEmpty)
                        _linhaDetalheBonita('Observação', observacao),
                    ],
                  ),
                ),
              ),
              // Botão fechar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Fechar'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Linha estilizada para o modal
  Widget _linhaDetalheBonita(String rotulo, String valor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(
              valor,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTipoFilter() {
    return DropdownButtonFormField<int?>(
      value: _selectedTipo,
      style: const TextStyle(
        color: Colors.black87, // texto da opção selecionada
        fontSize: 14,
      ),
      dropdownColor: Colors.white, // fundo do menu suspenso
      decoration: InputDecoration(
        labelText: 'Filtrar por tipo',
        labelStyle: const TextStyle(color: Colors.black87),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.grey),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade400),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.orange, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      items: const [
        DropdownMenuItem<int?>(
          value: null,
          child: Text('Todos', style: TextStyle(color: Colors.black87)),
        ),
        DropdownMenuItem<int?>(
          value: 0,
          child: Text('Campo', style: TextStyle(color: Colors.black87)),
        ),
        DropdownMenuItem<int?>(
          value: 1,
          child: Text('Restaurante', style: TextStyle(color: Colors.black87)),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _selectedTipo = value;
        });
      },
    );
  }

Widget _buildHistoricoContent() {
  final itensFiltrados = _getHistoricoFiltrado();

  if (_loadingHistorico) {
    return const Center(
      child: CircularProgressIndicator(color: Colors.orange),
    );
  }

  // ─── Agrupa itens por tipo (campo/restaurante) e por data_pedido + produto_nome ───
  final Map<String, List<Map<String, dynamic>>> gruposPorChave = {};

  for (final item in itensFiltrados) {
    final campoRaw = item['campo_ou_restaurante'];
    int tipoVal = 0;
    if (campoRaw is int) {
      tipoVal = campoRaw;
    } else if (campoRaw is String) {
      tipoVal = int.tryParse(campoRaw) ?? 0;
    }
    final dataPedido = item['data_pedido']?.toString() ?? '0000-00-00';
    final produtoNome = item['produto_nome']?.toString() ?? 'Produto';
    final tipoKey = (tipoVal == 1) ? 'restaurante' : 'campo';
    final key = '$tipoKey|$dataPedido|$produtoNome';
    gruposPorChave.putIfAbsent(key, () => []).add(item);
  }

  final List<Map<String, dynamic>> displayItems = [];
  final chavesOrdenadas = gruposPorChave.keys.toList();
  chavesOrdenadas.sort((a, b) {
    final dataA = a.split('|')[1];
    final dataB = b.split('|')[1];
    return dataB.compareTo(dataA);
  });

  for (final key in chavesOrdenadas) {
    final parts = key.split('|');
    if (parts.length < 3) continue;
    final tipo = parts[0];
    final dataPedido = parts[1];
    final produtoNome = parts[2];
    final itensDoGrupo = gruposPorChave[key]!;

    final totalQuantidade = itensDoGrupo.fold<int>(
      0,
      (sum, item) => sum + ((item['qtde'] as num?)?.toInt() ?? 0),
    );
    final qtdItens = itensDoGrupo.length;

    displayItems.add({
      'type': tipo,
      'date': dataPedido,
      'produto': produtoNome,
      'items': itensDoGrupo,
      'totalQuantidade': totalQuantidade,
    });
  }

  return Column(
    children: [
      // Barra de filtros
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: _buildClienteFilter()),
                const SizedBox(width: 12),
                Expanded(child: _buildStatusFilter()),
              ],
            ),
            const SizedBox(height: 8),
            _buildTipoFilter(),
          ],
        ),
      ),
      // Lista
      Expanded(
        child: displayItems.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history,
                      size: 80,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Nenhum item encontrado para este filtro',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tente alterar os filtros',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: _carregarHistorico,
                color: Colors.orange,
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: displayItems.length,
                  itemBuilder: (context, index) {
                    final entry = displayItems[index];
                    final String tipo = entry['type'];
                    final String dataPedido = entry['date'];
                    final String produtoNome = entry['produto'];
                    final List<Map<String, dynamic>> itensDoGrupo = entry['items'];
                    final int totalQtde = entry['totalQuantidade'];
                    final int qtdItens = itensDoGrupo.length;

                    final bool isRestaurante = (tipo == 'restaurante');
                    final Color corPrincipal = isRestaurante ? Colors.orange : Colors.green;
                    final IconData icone = isRestaurante ? Icons.restaurant : Icons.agriculture;

                    return GestureDetector(
                      onTap: () => _mostrarModalGrupo(
                        dataPedido,
                        itensDoGrupo,
                        isRestaurante ? 'Restaurante' : 'Campo',
                        corPrincipal,
                      ),
                      child: Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 2,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: corPrincipal.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: corPrincipal.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(icone, color: corPrincipal, size: 28),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _formatarData(dataPedido),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      produtoNome,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    // 🔥 FRASE INTEIRA EM NEGRITO 🔥
                                    Text(
                                      'Total: $totalQtde itens ($qtdItens ${qtdItens == 1 ? 'pedido' : 'pedidos'})',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right, color: Colors.grey),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    ],
  );
}
  void _mostrarModalGrupo(
  String dataGrupo,
  List<Map<String, dynamic>> itens,
  String tipo,       // "Campo" ou "Restaurante"
  Color corPrincipal,
) {
  final totalQuantidade = itens.fold<int>(
    0,
    (sum, item) => sum + ((item['qtde'] as num?)?.toInt() ?? 0),
  );

  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: corPrincipal.withOpacity(0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Cabeçalho com cor dinâmica
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: corPrincipal,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child: Row(
                children: [
                  Icon(
                    tipo == 'Campo' ? Icons.agriculture : Icons.restaurant,
                    color: Colors.white,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$tipo – ${_formatarData(dataGrupo)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${itens.length} ${itens.length == 1 ? 'item' : 'itens'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Conteúdo centralizado com total
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              child: Column(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 48, color: corPrincipal),
                  const SizedBox(height: 16),
                  const Text(
                    'Quantidade total de itens',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$totalQuantidade',
                    style: TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.bold,
                      color: corPrincipal,
                    ),
                  ),
                ],
              ),
            ),
            // Botão fechar com mesma cor
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: corPrincipal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Fechar'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Future<void> _carregarFilaImpressao() async {
    if (!mounted) return;
    setState(() => _loadingFila = true);
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null || token.isEmpty) {
        throw Exception('Usuário não autenticado');
      }
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": '''
      SELECT 
        fi.id, 
        fi.cod_produto, 
        fi.conteudo, 
        fi.caminho_arquivo, 
        fi.criado_em, 
        fi.processado, 
        fi.processado_em,
        fi.cod_cliente,
        fi.hora_consumo,
        fi.data_consumo,
        p.descricao as nome_produto,
        c.nome as nome_cliente
      FROM fila_impressao fi
      JOIN produtos p ON fi.cod_produto = p.cod_produto
      LEFT JOIN clientes c ON fi.cod_cliente = c.cod_cliente
      WHERE p.campo_ou_restaurante = 0
      ORDER BY fi.criado_em DESC
    ''',
          "params": [],
        }),
      );
      print('🔍 Resposta da fila: ${response.statusCode}');
      print('🔍 Corpo: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _filaImpressao = List<Map<String, dynamic>>.from(data['data'] ?? []);
          _loadingFila = false;
        });
      } else {
        throw Exception('Erro ao carregar fila: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Erro ao carregar fila de impressão: $e');
      setState(() => _loadingFila = false);
    }
  }

  // Método para imprimir (você pode implementar depois)
  Future<void> _imprimirItem(int id, String conteudo) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null) {
        _mostrarErro('Usuário não autenticado');
        return;
      }

      // TODO: Implementar a chamada para impressão real
      // Aqui você pode chamar a API de impressão ou enviar para a impressora

      _mostrarSucesso('Imprimindo item #$id...');

      // Após imprimir, marcar como processado
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/exec"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": '''
          UPDATE fila_impressao 
          SET processado = true, processado_em = NOW()
          WHERE id = \$1
        ''',
          "params": [id],
        }),
      );

      if (response.statusCode == 200) {
        _mostrarSucesso('Item #$id impresso e marcado como processado!');
        _carregarFilaImpressao();
      } else {
        _mostrarErro('Erro ao marcar como processado: ${response.body}');
      }
    } catch (e) {
      _mostrarErro('Erro: $e');
    }
  }

  DateTime _parseData(String dataStr) {
    try {
      final partes = dataStr.split('/');
      if (partes.length == 3) {
        final dia = int.parse(partes[0]);
        final mes = int.parse(partes[1]);
        final ano = int.parse(partes[2]);
        return DateTime(ano, mes, dia);
      }
    } catch (e) {
      // ignora
    }
    return DateTime(2000, 1, 1); // fallback
  }

  Widget _buildImpressaoContent() {
    print('🔍 _buildImpressaoContent: iniciando');
    final itensPendentes = _filaImpressao
        .where((item) => item['processado'] != true)
        .toList();
    print('📦 itensPendentes: ${itensPendentes.length}');

    if (_loadingFila) {
      print('⏳ _loadingFila = true');
      return const Center(
        child: CircularProgressIndicator(color: Colors.orange),
      );
    }

    if (itensPendentes.isEmpty) {
      print('🚫 Fila vazia');
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.print, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Fila de Impressão Vazia',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      );
    }

    // 1. Agrupar os itens por data (extraída do conteúdo)
    final Map<String, List<Map<String, dynamic>>> itensPorData = {};
    for (var item in itensPendentes) {
      final dados = _extrairDadosDoConteudo(item['conteudo']?.toString() ?? '');
      final dataStr = dados['data'] ?? '';
      print('📅 Item ID ${item['id']} - data extraída: "$dataStr"');
      if (dataStr.isEmpty) continue;
      itensPorData.putIfAbsent(dataStr, () => []).add(item);
    }
    print('🗂️ Datas encontradas: ${itensPorData.keys}');

    // 2. Ordenar as datas da mais antiga para a mais recente (crescente)
    final datasOrdenadas = itensPorData.keys.toList()
      ..sort((a, b) => _parseData(a).compareTo(_parseData(b)));
    print('📆 Datas ordenadas: $datasOrdenadas');

    // 3. Construir os cards para cada data
    final List<Widget> cards = [];
    for (var data in datasOrdenadas) {
      print('🃏 Processando data: $data');
      final itens = itensPorData[data]!;

      // Separar itens por período (manhã / tarde)
      final itensManha = itens.where((item) {
        final horario = item['hora_consumo']?.toString() ?? '';
        final hora = int.tryParse(horario.split(':')[0]) ?? 0;
        return hora >= 4 && hora <= 12;
      }).toList();

      final itensTarde = itens.where((item) {
        final horario = item['hora_consumo']?.toString() ?? '';
        final hora = int.tryParse(horario.split(':')[0]) ?? 0;
        return hora >= 13 && hora <= 18;
      }).toList();

      print('🌅 Manhã: ${itensManha.length} | 🌙 Tarde: ${itensTarde.length}');

      // Card da manhã
      if (itensManha.isNotEmpty) {
        print('➕ Adicionando card manhã para $data');
        cards.add(
          _buildPeriodCard(
            titulo: '🌅 Manhã (04:00 - 12:00)\n$data',
            icone: Icons.wb_sunny,
            cor: Colors.orange,
            itens: itensManha,
            selecionados: _selectedItemsManha,
            onToggleItem: (id, selected) {
              setState(() {
                if (selected) {
                  _selectedItemsManha.add(id);
                } else {
                  _selectedItemsManha.remove(id);
                }
              });
            },
            onSelectAll: (selecionarTodos) {
              setState(() {
                if (selecionarTodos) {
                  _selectedItemsManha.addAll(
                    itensManha.map((i) => i['id'] as int),
                  );
                } else {
                  _selectedItemsManha.removeWhere(
                    (id) => itensManha.any((i) => i['id'] == id),
                  );
                }
              });
            },
            onImprimir: () {
              final idsSelecionados = _selectedItemsManha
                  .where((id) => itensManha.any((i) => i['id'] == id))
                  .toSet();
              if (idsSelecionados.isEmpty) {
                _mostrarErro('Selecione pelo menos um item para imprimir');
                return;
              }
              final itensSelecionados = itensManha
                  .where((i) => idsSelecionados.contains(i['id']))
                  .toList();
              _imprimirTodos(itensSelecionados);
            },
          ),
        );
        cards.add(const SizedBox(height: 12));
      }

      // Card da tarde
      if (itensTarde.isNotEmpty) {
        print('➕ Adicionando card tarde para $data');
        cards.add(
          _buildPeriodCard(
            titulo: '🌙 Tarde (13:00 - 18:00)\n$data',
            icone: Icons.nights_stay,
            cor: Colors.indigo,
            itens: itensTarde,
            selecionados: _selectedItemsTarde,
            onToggleItem: (id, selected) {
              setState(() {
                if (selected) {
                  _selectedItemsTarde.add(id);
                } else {
                  _selectedItemsTarde.remove(id);
                }
              });
            },
            onSelectAll: (selecionarTodos) {
              setState(() {
                if (selecionarTodos) {
                  _selectedItemsTarde.addAll(
                    itensTarde.map((i) => i['id'] as int),
                  );
                } else {
                  _selectedItemsTarde.removeWhere(
                    (id) => itensTarde.any((i) => i['id'] == id),
                  );
                }
              });
            },
            onImprimir: () {
              final idsSelecionados = _selectedItemsTarde
                  .where((id) => itensTarde.any((i) => i['id'] == id))
                  .toSet();
              if (idsSelecionados.isEmpty) {
                _mostrarErro('Selecione pelo menos um item para imprimir');
                return;
              }
              final itensSelecionados = itensTarde
                  .where((i) => idsSelecionados.contains(i['id']))
                  .toList();
              _imprimirTodos(itensSelecionados);
            },
          ),
        );
        cards.add(const SizedBox(height: 12));
      }
    }

    print('✅ Cards construídos: ${cards.length}');
    return RefreshIndicator(
      onRefresh: _carregarFilaImpressao,
      color: Colors.orange,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(children: cards),
      ),
    );
  }

  Widget _buildPeriodCard({
    required String titulo,
    required IconData icone,
    required MaterialColor cor,
    required List<Map<String, dynamic>> itens,
    required Set<int> selecionados,
    required Function(int id, bool selected) onToggleItem,
    required Function(bool selecionarTodos) onSelectAll,
    required VoidCallback onImprimir,
  }) {
    print('🃏 _buildPeriodCard: "$titulo" (${itens.length} itens)');
    final todosSelecionados =
        itens.isNotEmpty && itens.every((i) => selecionados.contains(i['id']));
    final algumSelecionado = selecionados.isNotEmpty;
    print(
      '   Todos selecionados: $todosSelecionados, algum: $algumSelecionado',
    );

    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabeçalho do Card
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(icone, color: cor.shade700, size: 20),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          titulo,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: cor.shade800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${itens.length} itens',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Linha de seleção em massa e botão de impressão
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Checkbox(
                      value: todosSelecionados,
                      onChanged: (value) => onSelectAll(value ?? false),
                      activeColor: cor.shade700,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Selecionar todos',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: onImprimir,
                  icon: const Icon(Icons.print, size: 16),
                  label: Text(
                    algumSelecionado
                        ? 'Imprimir (${selecionados.length})'
                        : 'Imprimir',
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    minimumSize: const Size(0, 36),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: Colors.grey.shade300),
            const SizedBox(height: 8),

            // Lista de itens com checkbox
            ...itens.map((item) {
              final id = item['id'] as int;
              final dados = _extrairDadosDoConteudo(
                item['conteudo']?.toString() ?? '',
              );
              final cliente = dados['cliente'] ?? 'Cliente não informado';
              final quantidade = dados['quantidade'] ?? '1';
              final produto = dados['produto'] ?? 'Produto';
              final observacao = dados['observacao'] ?? '';
              final local = dados['local'] ?? '';
              final data = dados['data'] ?? '';
              final horario = item['hora_consumo'] ?? '';

              // Construir a parte da data/hora com o prefixo correto
              String dataTexto = '';
              if (data.isNotEmpty || horario.isNotEmpty) {
                dataTexto = ' - Data Consumo: $data';
                if (horario.isNotEmpty) {
                  dataTexto += ' às $horario';
                }
              }

              // Construir a parte do local com o prefixo
              String localTexto = '';
              if (local.isNotEmpty) {
                localTexto = ' - Local de Entrega: $local';
              }

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Checkbox(
                      value: selecionados.contains(id),
                      onChanged: (selected) =>
                          onToggleItem(id, selected ?? false),
                      activeColor: cor.shade700,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black87,
                            fontWeight: FontWeight.bold,
                          ),
                          children: [
                            TextSpan(
                              text: '$cliente - ${quantidade}x $produto',
                            ),
                            if (observacao.isNotEmpty)
                              TextSpan(text: ' - Obs: $observacao'),
                            TextSpan(text: localTexto),
                            TextSpan(text: dataTexto),
                          ],
                        ),
                        overflow: TextOverflow.visible,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Map<String, String> _extrairDadosDoConteudo(String conteudo) {
    final Map<String, String> dados = {};

    // Extrair a data (primeira linha no formato dd/MM/yyyy após o cabeçalho)
    final dataMatch = RegExp(r'(\d{2}/\d{2}/\d{4})').firstMatch(conteudo);
    dados['data'] = dataMatch?.group(1)?.trim() ?? '';

    // Extrair a linha principal do pedido (está entre a data e a linha de traços)
    final linhaMatch = RegExp(
      r'\d{2}/\d{2}/\d{4}\r?\n(.+?)\r?\n-+',
      dotAll: true,
    ).firstMatch(conteudo);
    final linha = linhaMatch?.group(1)?.trim() ?? '';
    if (linha.isEmpty) return dados;

    // 1. Cliente (até o primeiro " - ")
    final clienteMatch = RegExp(r'^(.*?) - ').firstMatch(linha);
    dados['cliente'] = clienteMatch?.group(1)?.trim() ?? '';

    // 2. Quantidade e Produto (formato: "123x Produto")
    final qtdProdMatch = RegExp(r' - (\d+)x (.*?) - ').firstMatch(linha);
    if (qtdProdMatch != null) {
      dados['quantidade'] = qtdProdMatch.group(1)?.trim() ?? '1';
      dados['produto'] = qtdProdMatch.group(2)?.trim() ?? '';
    }

    // 3. Local de entrega (até o horário, que é "hh:mm")
    final localMatch = RegExp(
      r' - (.*?) - \d{2}:\d{2} - Obs: ',
    ).firstMatch(linha);
    dados['local'] = localMatch?.group(1)?.trim() ?? '';

    // 4. Horário de consumo
    final horarioMatch = RegExp(r' - (\d{2}:\d{2}) - Obs: ').firstMatch(linha);
    dados['horario'] = horarioMatch?.group(1)?.trim() ?? '';

    // 5. Observação (até " - R$ ")
    final obsMatch = RegExp(r' - Obs: (.*?) - R\$ ').firstMatch(linha);
    dados['observacao'] = obsMatch?.group(1)?.trim() ?? '';

    // 6. Preço unitário
    final precoMatch = RegExp(r' - R\$ ([\d\.]+) - Total:').firstMatch(linha);
    dados['preco'] = precoMatch?.group(1)?.trim() ?? '';

    // 7. Total do item
    final totalMatch = RegExp(
      r' - Total: R\$ ([\d\.]+) - Usuário:',
    ).firstMatch(linha);
    dados['total'] = totalMatch?.group(1)?.trim() ?? '';

    // 8. Usuário
    final userMatch = RegExp(r' - Usuário: (.*)$').firstMatch(linha);
    dados['usuario'] = userMatch?.group(1)?.trim() ?? '';

    // Opcional: se algum campo não foi extraído, mantém valores padrão
    if (dados['quantidade']?.isEmpty ?? true) dados['quantidade'] = '1';
    if (dados['produto']?.isEmpty ?? true) dados['produto'] = 'Produto';
    if (dados['cliente']?.isEmpty ?? true)
      dados['cliente'] = 'Cliente não informado';

    return dados;
  }

  // Método para imprimir todos os itens de uma vez
  Future<void> _imprimirTodos(List<Map<String, dynamic>> itens) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null) {
        _mostrarErro('Usuário não autenticado');
        return;
      }

      final ids = itens.map((item) => item['id']).toList();

      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/smb/print/processar"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({"ids": ids}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final processados = data['processados'] ?? 0;
        _mostrarSucesso('$processados itens processados!');
        _carregarFilaImpressao();
      } else {
        _mostrarErro('Erro ao processar: ${response.body}');
      }
    } catch (e) {
      _mostrarErro('Erro: $e');
    }
  }

  Future<void> _reprocessarItem(int id) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null) {
        _mostrarErro('Usuário não autenticado');
        return;
      }
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/exec"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": '''
          UPDATE fila_impressao 
          SET processado = false, processado_em = NULL
          WHERE id = \$1
        ''',
          "params": [id],
        }),
      );
      if (response.statusCode == 200) {
        _mostrarSucesso('Item #$id reenviado para impressão');
        _carregarFilaImpressao();
      } else {
        _mostrarErro('Erro ao reprocessar: ${response.body}');
      }
    } catch (e) {
      _mostrarErro('Erro: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Cozinha - Controle de Pedidos'),
        backgroundColor: Colors.orange.shade700,
        foregroundColor: Colors.white,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _carregarPedidos,
            tooltip: 'Atualizar',
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () {
              authProvider.logout();
              Navigator.pushReplacementNamed(context, AppRoutes.login);
            },
            tooltip: 'Sair',
          ),
        ],
      ),
      body: _selectedIndex == 0
          ? Column(
              children: [
                // DOIS FILTROS ADICIONADOS AQUI
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(child: _buildClienteFilterPedidos()),
                      const SizedBox(width: 12),
                      Expanded(child: _buildStatusFilterPedidos()),
                    ],
                  ),
                ),
                // CONTEÚDO ORIGINAL (INALTERADO)
                Expanded(
                  child: _loading
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(
                                color: Colors.orange.shade700,
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Carregando itens...',
                                style: TextStyle(color: Colors.black54),
                              ),
                            ],
                          ),
                        )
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
                                'Nenhum item ${_statusMap[_statusFilter]!.toLowerCase()}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  color: Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Os itens aparecerão aqui automaticamente',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _carregarPedidos,
                          color: Colors.orange,
                          backgroundColor: Colors.white,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _pedidos.length,
                            itemBuilder: (context, index) {
                              final item = _pedidos[index];
                              final status = item['status'] as int;
                              final isEmProducao = status == 2;
                              final isAceito = status == 1;
                              final codItensVenda =
                                  item['cod_itens_venda'] as int;
                              final temFotos =
                                  (_fotosPorItem[codItensVenda]?.isNotEmpty ??
                                  false);

                              String formatarValor(double valor) {
                                return valor
                                    .toStringAsFixed(2)
                                    .replaceAll('.', ',');
                              }

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                elevation: 2,
                                color: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: Colors.grey.shade200,
                                    width: 1,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  color: _statusColors[status],
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Center(
                                                  child: Text(
                                                    '$codItensVenda',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Item #$codItensVenda',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16,
                                                      color: Colors.black87,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    'Pedido #${item['cod_venda']}',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          Colors.grey.shade700,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          _statusColors[status]
                                                              ?.withOpacity(
                                                                0.1,
                                                              ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            4,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      _statusMap[status]!,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            _statusColors[status],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (temFotos)
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.photo_library,
                                                    size: 18,
                                                  ),
                                                  color: Colors.purple,
                                                  onPressed: () =>
                                                      _mostrarModalVisualizacao(
                                                        codItensVenda,
                                                      ),
                                                  tooltip: 'Ver fotos tiradas',
                                                ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.visibility,
                                                  size: 18,
                                                ),
                                                color: Colors.blue,
                                                onPressed: () =>
                                                    _verDetalhesPedido(
                                                      item['cod_venda'],
                                                      codItensVenda,
                                                    ),
                                                tooltip: 'Ver detalhes do item',
                                              ),
                                              if (isAceito)
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.arrow_forward,
                                                    size: 18,
                                                  ),
                                                  color: Colors.orange,
                                                  onPressed: () =>
                                                      _atualizarStatus(
                                                        codItensVenda,
                                                        2,
                                                      ),
                                                  tooltip: 'Iniciar produção',
                                                ),
                                              if (isEmProducao)
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.camera_alt,
                                                    size: 18,
                                                  ),
                                                  color: Colors.green,
                                                  onPressed: () =>
                                                      _chamarModalAntesDaCamera(
                                                        codItensVenda,
                                                      ),
                                                  tooltip:
                                                      'Tirar foto e finalizar',
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Divider(
                                        color: Colors.grey.shade200,
                                        height: 1,
                                      ),
                                      const SizedBox(height: 12),
                                      if (item['nome_cliente'] != null)
                                        Container(
                                          width: double.infinity,
                                          margin: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          child: Text(
                                            'Cliente: ${item['nome_cliente']}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),
                                      Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Produto:',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                                color: Colors.black87,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              width: double.infinity,
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade50,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                  color: Colors.grey.shade200,
                                                ),
                                              ),
                                              child: Text(
                                                item['produto_nome'] ??
                                                    'Produto #${item['cod_produto']}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey.shade800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.shopping_bag,
                                                  size: 14,
                                                  color: Colors.blue,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Quantidade: ${item['qtde']}',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.black87,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.attach_money,
                                                  size: 14,
                                                  color: Colors.green,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'R\$ ${formatarValor(double.tryParse(item['valor_unitario'].toString()) ?? 0)}',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.black87,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.payments,
                                                  size: 14,
                                                  color: Colors.green.shade800,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Total: R\$ ${formatarValor(double.tryParse(item['valor_total'].toString()) ?? 0)}',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        Colors.green.shade800,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (item['local'] != null &&
                                              item['local']
                                                  .toString()
                                                  .isNotEmpty)
                                            Container(
                                              width: double.infinity,
                                              margin: const EdgeInsets.only(
                                                bottom: 4,
                                              ),
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.location_on,
                                                    size: 14,
                                                    color: Colors.green,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      'Local: ${item['local']}',
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        color: Colors.black87,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (item['obs_item'] != null &&
                                              item['obs_item']
                                                  .toString()
                                                  .isNotEmpty)
                                            Container(
                                              width: double.infinity,
                                              margin: const EdgeInsets.only(
                                                bottom: 4,
                                              ),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Icon(
                                                    Icons.note,
                                                    size: 14,
                                                    color:
                                                        Colors.amber.shade800,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      'Obs: ${item['obs_item']}',
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        color: Colors.black87,
                                                        fontStyle:
                                                            FontStyle.italic,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          Container(
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.shopping_cart,
                                                  size: 14,
                                                  color: Colors.blue,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Venda: ${_formatarData(item['data_venda']?.toString() ?? '')}',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.black87,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(
                                              bottom: 8,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.event_available,
                                                  size: 14,
                                                  color: Colors.orange,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Envio: ${_formatarData(item['data_pedido']?.toString() ?? '')}',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.black87,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (isEmProducao)
                                        const SizedBox(height: 12),
                                      if (isEmProducao)
                                        SizedBox(
                                          width: double.infinity,
                                          child: ElevatedButton.icon(
                                            onPressed: () =>
                                                _chamarModalAntesDaCamera(
                                                  codItensVenda,
                                                ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.green,
                                              foregroundColor: Colors.white,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 10,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.camera_alt,
                                              size: 18,
                                            ),
                                            label: const Text(
                                              'TIRAR FOTO E FINALIZAR ITEM',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            )
          : _selectedIndex == 1
          ? _buildVendasContent()
          : _selectedIndex == 2
          ? _buildHistoricoContent()
          : _buildImpressaoContent(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        backgroundColor: Colors.white,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          setState(() => _selectedIndex = index);
          if (index == 0) {
            _carregarPedidos();
          } else if (index == 2) {
            _carregarHistorico();
          } else if (index == 3) {
            _carregarFilaImpressao();
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.kitchen), label: 'Fotos'),
          BottomNavigationBarItem(
            icon: Icon(Icons.attach_money),
            label: 'Vendas',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'Histórico',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.print), label: 'Impressão'),
        ],
        selectedItemColor: Colors.orange.shade700,
        unselectedItemColor: Colors.grey,
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton(
              onPressed: _carregarPedidos,
              backgroundColor: Colors.orange.shade700,
              foregroundColor: Colors.white,
              elevation: 2,
              child: const Icon(Icons.refresh),
            )
          : null,
    );
  }
}

// ==================== PÁGINA DE PRODUTOS DO GRUPO ====================
class GrupoProdutosPage extends StatefulWidget {
  final int codGrupo;
  final String nomeGrupo;
  const GrupoProdutosPage({
    super.key,
    required this.codGrupo,
    required this.nomeGrupo,
  });

  @override
  State<GrupoProdutosPage> createState() => _GrupoProdutosPageState();
}

class _GrupoProdutosPageState extends State<GrupoProdutosPage> {
  List<Map<String, dynamic>> _produtos = [];
  List<Map<String, dynamic>> _clientes = []; // lista de clientes
  List<Map<String, dynamic>> _locaisEntrega =
      []; // locais do cliente selecionado
  bool _loading = true;
  String? _erro;
  List<Map<String, dynamic>> _usuariosDoCliente = [];

  @override
  void initState() {
    super.initState();
    _carregarProdutos();
    _carregarClientes();
  }

  Future<void> _carregarClientes() async {
    try {
      final result = await PostgresService().executeQuery(
        'SELECT cod_cliente, nome FROM clientes ORDER BY nome',
      );
      setState(() => _clientes = result);
    } catch (e) {
      print('Erro ao carregar clientes: $e');
      _clientes = [];
    }
  }

  Future<void> _carregarLocaisDoCliente(int codCliente) async {
    try {
      final result = await PostgresService().executeQuery(
        "SELECT descricao, numero, bairro FROM clientes_cobranca WHERE cod_cliente = \$1 ORDER BY descricao",
        [codCliente],
      );
      setState(() => _locaisEntrega = result);
      if (_locaisEntrega.isEmpty) {
        // fallback se não houver locais cadastrados
        _locaisEntrega = [
          {
            'descricao': 'Fazenda Principal',
            'numero': 'S/N',
            'bairro': 'Zona Rural',
          },
          {
            'descricao': 'Galpão de Estoque',
            'numero': '100',
            'bairro': 'Centro',
          },
        ];
      }
    } catch (e) {
      print('Erro ao carregar locais de entrega: $e');
      _locaisEntrega = [
        {
          'descricao': 'Fazenda Principal',
          'numero': 'S/N',
          'bairro': 'Zona Rural',
        },
        {'descricao': 'Galpão de Estoque', 'numero': '100', 'bairro': 'Centro'},
      ];
    }
  }

  Future<void> _carregarUsuariosDoCliente(int codCliente) async {
    try {
      final result = await PostgresService().executeQuery(
        "SELECT cod_usuario, nome FROM usuarios WHERE cod_cliente = \$1",
        [codCliente],
      );
      _usuariosDoCliente = result
          .map(
            (row) => {'cod_usuario': row['cod_usuario'], 'nome': row['nome']},
          )
          .toList();
    } catch (e) {
      print('Erro ao carregar usuários: $e');
      _usuariosDoCliente = [];
    }
  }

  Future<void> _carregarProdutos() async {
    setState(() => _loading = true);
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null || token.isEmpty) {
        throw Exception('Usuário não autenticado');
      }
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": '''
            SELECT cod_produto, descricao, preco, imagem_thumb_bytea
            FROM produtos
            WHERE cod_grupo = \$1
            ORDER BY descricao
          ''',
          "params": [widget.codGrupo],
        }),
      );
      if (response.statusCode != 200) {
        throw Exception('Erro ao carregar produtos: ${response.statusCode}');
      }
      final data = jsonDecode(response.body);
      setState(() {
        _produtos = List<Map<String, dynamic>>.from(data['data'] ?? []);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _erro = e.toString();
        _loading = false;
      });
    }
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
    } catch (_) {}
    return null;
  }

  // ==================== MÉTODOS PARA REALIZAR PEDIDO ====================
  Future<String> _buscarCompartilhamento() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (token == null) return '';
      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query": "SELECT compartilhamento FROM grupo_impressao LIMIT 1",
          "params": [],
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['data'] != null && data['data'].isNotEmpty) {
          return data['data'][0]['compartilhamento']?.toString() ?? '';
        }
      }
    } catch (e) {
      print('Erro ao buscar compartilhamento: $e');
    }
    return '';
  }

  String _montarConteudo({
    required String clienteNome,
    required String produtoNome,
    required int quantidade,
    required double preco,
    required double totalItem,
    required String local,
    required String horario,
    required DateTime dataConsumo,
    required String compartilhamento,
  }) {
    String conteudo = '';
    if (compartilhamento.isNotEmpty) {
      conteudo += compartilhamento.trim() + '\r\n';
      conteudo += '\r\n';
    }
    conteudo += '========================================\r\n';
    conteudo += '\x1B\x45\x01'; // negrito on
    conteudo += '    Santa Fe Refeicoes\r\n';
    conteudo += '\x1B\x45\x00'; // negrito off
    conteudo += '========================================\r\n\r\n';
    conteudo += 'Cliente: $clienteNome\r\n';
    conteudo += 'Usuario: Cozinha\r\n';
    conteudo += '\r\n';
    conteudo += 'Produto: $produtoNome\r\n';
    conteudo += 'Quantidade: $quantidade\r\n';
    conteudo += 'Preco unitario: R\$${preco.toStringAsFixed(2)}\r\n';
    conteudo += 'Total: R\$${totalItem.toStringAsFixed(2)}\r\n';
    conteudo += '\r\n';
    conteudo += 'Local de Entrega: $local\r\n';
    conteudo += 'Horario consumo: $horario\r\n';
    conteudo += '\r\n';
    conteudo += 'Observacao: \r\n';
    conteudo += '\r\n';
    String dataConsumoFormatada = DateFormat('dd/MM/yyyy').format(dataConsumo);
    conteudo += 'Data consumo: $dataConsumoFormatada\r\n';
    conteudo += '\r\n================Fim==============\r\n';
    if (!conteudo.endsWith('\r\n')) conteudo += '\r\n';
    return conteudo;
  }

  Future<void> _mostrarModalDadosConsumo(
    Map<String, dynamic> produto,
    int quantidade,
  ) async {
    final preco = (produto['preco'] as num?)?.toDouble() ?? 0;

    DateTime dataPedido = DateTime.now();
    Map<String, dynamic>? clienteSelecionado;
    String? localSelecionado;
    String horarioSelecionado = '12:00';
    int? usuarioSelecionado; // ← NOVO
    final observacaoController = TextEditingController();

    final DateTime dataMinimaPermitida = DateTime.now();

    final List<String> horariosFixos = [
      '04:00',
      '04:30',
      '05:00',
      '05:30',
      '06:00',
      '06:30',
      '07:00',
      '07:30',
      '08:00',
      '08:30',
      '09:00',
      '09:30',
      '10:00',
      '10:30',
      '11:00',
      '11:30',
      '12:00',
      '13:00',
      '18:00',
    ];

    if (_clientes.isEmpty) await _carregarClientes();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Cabeçalho (igual)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFFECACA),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.feed,
                            color: Color(0xFFBE123C),
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Dados Consumo',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFBE123C),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Produto (igual)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F9FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFE0F2FE),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.shopping_bag,
                            color: Color(0xFF0369A1),
                            size: 18,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              produto['descricao'] ?? 'Produto',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF0369A1),
                              ),
                            ),
                          ),
                          Text(
                            'x$quantidade',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0369A1),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Cliente (igual)
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFDA4AF).withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Cliente',
                          labelStyle: TextStyle(
                            color: const Color(0xFF0369A1),
                            fontWeight: FontWeight.w500,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0F2FE),
                              width: 1.5,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0F2FE),
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: const Color(0xFFFB7185).withOpacity(0.6),
                              width: 2,
                            ),
                          ),
                          prefixIcon: const Icon(
                            Icons.person,
                            color: Color(0xFF0369A1),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: Theme(
                            data: Theme.of(
                              context,
                            ).copyWith(canvasColor: Colors.white),
                            child: DropdownButton<Map<String, dynamic>>(
                              value: clienteSelecionado,
                              hint: Text(
                                'Selecione um cliente',
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                              isExpanded: true,
                              icon: const Icon(
                                Icons.arrow_drop_down,
                                color: Color(0xFF0369A1),
                              ),
                              dropdownColor: Colors.white,
                              items: _clientes.map((cliente) {
                                return DropdownMenuItem<Map<String, dynamic>>(
                                  value: cliente,
                                  child: Text(
                                    cliente['nome'] ??
                                        'Cliente #${cliente['cod_cliente']}',
                                    style: const TextStyle(
                                      color: Colors.black87,
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) async {
                                setStateDialog(() {
                                  clienteSelecionado = value;
                                  localSelecionado = null;
                                  usuarioSelecionado = null; // limpa usuário
                                });
                                if (value != null) {
                                  await _carregarLocaisDoCliente(
                                    value['cod_cliente'],
                                  );
                                  await _carregarUsuariosDoCliente(
                                    value['cod_cliente'],
                                  ); // ← NOVO
                                  setStateDialog(() {});
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Local de Entrega (igual)
                    if (clienteSelecionado != null)
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFDA4AF).withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Local de Entrega',
                            labelStyle: TextStyle(
                              color: const Color(0xFF0369A1),
                              fontWeight: FontWeight.w500,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFE0F2FE),
                                width: 1.5,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFE0F2FE),
                                width: 1.5,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: const Color(0xFFFB7185).withOpacity(0.6),
                                width: 2,
                              ),
                            ),
                            prefixIcon: const Icon(
                              Icons.location_on,
                              color: Color(0xFF0369A1),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 16,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: Theme(
                              data: Theme.of(
                                context,
                              ).copyWith(canvasColor: Colors.white),
                              child: DropdownButton<String>(
                                value: localSelecionado,
                                hint: Text(
                                  'Selecione um local',
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                                isExpanded: true,
                                icon: const Icon(
                                  Icons.arrow_drop_down,
                                  color: Color(0xFF0369A1),
                                ),
                                dropdownColor: Colors.white,
                                items: [
                                  const DropdownMenuItem<String>(
                                    value: '',
                                    child: Text(
                                      'Nenhum local selecionado',
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                  ),
                                  ..._locaisEntrega.map((local) {
                                    final endereco =
                                        "${local['descricao']}, ${local['numero']} - ${local['bairro']}";
                                    return DropdownMenuItem<String>(
                                      value: endereco,
                                      child: Text(
                                        endereco,
                                        style: const TextStyle(
                                          color: Colors.black87,
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                                onChanged: (value) => setStateDialog(
                                  () => localSelecionado = value,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    const SizedBox(height: 16),

                    // NOVO: Usuário (Funcionário) – aparece se o cliente tiver usuários
                    if (clienteSelecionado != null &&
                        _usuariosDoCliente.isNotEmpty)
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFDA4AF).withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Funcionário responsável',
                            labelStyle: TextStyle(
                              color: const Color(0xFF0369A1),
                              fontWeight: FontWeight.w500,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFE0F2FE),
                                width: 1.5,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFE0F2FE),
                                width: 1.5,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: const Color(0xFFFB7185).withOpacity(0.6),
                                width: 2,
                              ),
                            ),
                            prefixIcon: const Icon(
                              Icons.person_outline,
                              color: Color(0xFF0369A1),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 16,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: Theme(
                              data: Theme.of(
                                context,
                              ).copyWith(canvasColor: Colors.white),
                              child: DropdownButton<int>(
                                value: usuarioSelecionado,
                                hint: Text(
                                  'Selecione um funcionário',
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                                isExpanded: true,
                                icon: const Icon(
                                  Icons.arrow_drop_down,
                                  color: Color(0xFF0369A1),
                                ),
                                dropdownColor: Colors.white,
                                items: [
                                  const DropdownMenuItem<int>(
                                    value: null,
                                    child: Text('Nenhum funcionário'),
                                  ),
                                  ..._usuariosDoCliente.map((user) {
                                    return DropdownMenuItem<int>(
                                      value: user['cod_usuario'],
                                      child: Text(
                                        user['nome'] ??
                                            'Usuário ${user['cod_usuario']}',
                                        style: const TextStyle(
                                          color: Colors.black87,
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                                onChanged: (value) => setStateDialog(
                                  () => usuarioSelecionado = value,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    const SizedBox(height: 16),

                    // Data do Pedido (igual)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFD1FAE5),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today,
                            color: Color(0xFF047857),
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Data do Pedido:',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: const Color(
                                      0xFF047857,
                                    ).withOpacity(0.7),
                                  ),
                                ),
                                Text(
                                  DateFormat('dd/MM/yyyy').format(dataPedido),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF047857),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: dataPedido,
                                firstDate: dataMinimaPermitida,
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                              );
                              if (picked != null)
                                setStateDialog(() => dataPedido = picked);
                            },
                            child: const Text(
                              'Alterar',
                              style: TextStyle(color: Colors.black87),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Horário de Consumo (igual)
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFDA4AF).withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Horário de Consumo',
                          labelStyle: TextStyle(
                            color: const Color(0xFF0369A1),
                            fontWeight: FontWeight.w500,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0F2FE),
                              width: 1.5,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0F2FE),
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: const Color(0xFFFB7185).withOpacity(0.6),
                              width: 2,
                            ),
                          ),
                          prefixIcon: const Icon(
                            Icons.access_time,
                            color: Color(0xFF0369A1),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: Theme(
                            data: Theme.of(
                              context,
                            ).copyWith(canvasColor: Colors.white),
                            child: DropdownButton<String>(
                              value: horarioSelecionado,
                              hint: Text(
                                'Selecione um horário',
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                              isExpanded: true,
                              icon: const Icon(
                                Icons.arrow_drop_down,
                                color: Color(0xFF0369A1),
                              ),
                              dropdownColor: Colors.white,
                              items: horariosFixos.map((horario) {
                                return DropdownMenuItem<String>(
                                  value: horario,
                                  child: Text(
                                    horario,
                                    style: const TextStyle(
                                      color: Colors.black87,
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) => setStateDialog(
                                () => horarioSelecionado = value ?? '12:00',
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Observação (igual)
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFDA4AF).withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: observacaoController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: 'Observação',
                          labelStyle: TextStyle(
                            color: const Color(0xFF0369A1),
                            fontWeight: FontWeight.w500,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0F2FE),
                              width: 1.5,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0F2FE),
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: const Color(0xFFFB7185).withOpacity(0.6),
                              width: 2,
                            ),
                          ),
                          prefixIcon: const Icon(
                            Icons.notes,
                            color: Color(0xFF0369A1),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 16,
                          ),
                          alignLabelWithHint: true,
                        ),
                        style: const TextStyle(color: Colors.black87),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Botões
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(
                              'Cancelar',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () async {
                              if (clienteSelecionado == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Selecione um cliente'),
                                    backgroundColor: Colors.orange,
                                  ),
                                );
                                return;
                              }
                              if (localSelecionado == null ||
                                  localSelecionado!.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Selecione um local de entrega',
                                    ),
                                    backgroundColor: Colors.orange,
                                  ),
                                );
                                return;
                              }
                              // Se não houver usuário selecionado, passamos null (o backend usará o padrão)
                              Navigator.pop(context);
                              await _finalizarPedidoDireto(
                                produto,
                                quantidade,
                                clienteId: clienteSelecionado!['cod_cliente'],
                                clienteNome: clienteSelecionado!['nome'],
                                local: localSelecionado!,
                                observacao: observacaoController.text,
                                dataPedido: dataPedido,
                                horario: horarioSelecionado,
                                codUsuario:
                                    usuarioSelecionado, // ← NOVO parâmetro
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFDC3B40),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Salvar',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _finalizarPedidoDireto(
    Map<String, dynamic> produto,
    int quantidade, {
    required int clienteId,
    required String clienteNome,
    required String local,
    required String observacao,
    required DateTime dataPedido,
    required String horario,
    int? codUsuario, // opcional, se não informado usa o do auth
  }) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final codUsuarioFinal = codUsuario ?? auth.codUsuario ?? 1;
    final preco = (produto['preco'] as num?)?.toDouble() ?? 0;
    final totalItem = preco * quantidade;
    final codProduto = produto['cod_produto'];
    final dataConsumoStr = DateFormat('yyyy-MM-dd').format(dataPedido);

    print('=== FINALIZANDO PEDIDO ===');
    print(
      'clienteId: $clienteId, codUsuario: $codUsuarioFinal, produto: $codProduto',
    );

    try {
      // 1. Inserir venda (sem RETURNING)
      print('1. Inserindo venda...');
      await PostgresExecService().execute(
        '''
      INSERT INTO vendas (cod_cliente, cod_usuario, data, hora, valor_total)
      VALUES (\$1, \$2, CURRENT_DATE, CURRENT_TIME, \$3)
      ''',
        [clienteId, codUsuarioFinal, totalItem],
      );

      // 2. Buscar o último cod_venda inserido (para este cliente e usuário)
      final codVendaResult = await PostgresService().executeQuery(
        "SELECT cod_venda FROM vendas WHERE cod_cliente = \$1 AND cod_usuario = \$2 ORDER BY cod_venda DESC LIMIT 1",
        [clienteId, codUsuarioFinal],
      );
      if (codVendaResult.isEmpty) {
        throw Exception('Não foi possível obter o código da venda');
      }
      final codVenda = codVendaResult.first['cod_venda'];
      print('Venda inserida. cod_venda: $codVenda');

      // 3. Inserir item da venda
      print('2. Inserindo item da venda...');
      await PostgresExecService().execute(
        '''
      INSERT INTO itens_vendas (
        cod_venda, cod_produto, qtde, valor_unitario, valor_total,
        obs_item, cancelado, data_pedido, fazenda, local, status, hora, usuarios_consumo
      ) VALUES (
        \$1, \$2, \$3, \$4, \$5, \$6, 'N', \$7::date, \$8, \$9, \$10, CURRENT_TIME, \$11::jsonb
      )
      ''',
        [
          codVenda,
          codProduto,
          quantidade,
          preco,
          totalItem,
          observacao,
          dataConsumoStr,
          '', // fazenda
          local,
          1, // status (inteiro)
          '[]', // usuarios_consumo
        ],
      );
      print('Item inserido com sucesso');

      // 4. Montar conteúdo e enviar para impressão
      print('3. Montando conteúdo para impressão...');
      final compartilhamento = await _buscarCompartilhamento();
      final conteudo = _montarConteudo(
        clienteNome: clienteNome,
        produtoNome: produto['descricao'] ?? 'Produto',
        quantidade: quantidade,
        preco: preco,
        totalItem: totalItem,
        local: local,
        horario: horario,
        dataConsumo: dataPedido,
        compartilhamento: compartilhamento,
      );

      final token = auth.token;
      if (token != null && token.isNotEmpty) {
        print('Enviando para API de impressão...');
        final response = await http.post(
          Uri.parse('https://santaferefeicoes.com.br/api/smb/print-pedido'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'cod_produto': codProduto,
            'conteudo': conteudo,
            'data_pedido': dataConsumoStr,
            'cod_cliente': clienteId,
            'hora_consumo': horario,
            'data_consumo': dataConsumoStr,
          }),
        );
        print('Resposta API: ${response.statusCode}');
      } else {
        print('Token não disponível, pulando impressão');
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pedido de ${quantidade}x ${produto['descricao']} realizado!',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
      print('=== PEDIDO FINALIZADO COM SUCESSO ===');
    } catch (e, stacktrace) {
      print('=== ERRO NA FINALIZAÇÃO ===');
      print('Erro: $e');
      print(stacktrace);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao fazer pedido: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _mostrarModalQuantidade(Map<String, dynamic> produto) {
    int quantidade = 1;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          produto['descricao'] ?? 'Produto',
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quantidade:',
              style: TextStyle(fontSize: 14, color: Colors.black87),
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: '1',
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.black87),
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                hintText: 'Digite a quantidade',
                hintStyle: TextStyle(color: Colors.grey.shade500),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              onChanged: (value) {
                quantidade = int.tryParse(value) ?? 1;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _mostrarModalDadosConsumo(produto, quantidade);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(widget.nomeGrupo),
        backgroundColor: Colors.orange.shade700,
        foregroundColor: Colors.white,
        elevation: 1,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
          : _erro != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(
                    'Erro ao carregar produtos:\n$_erro',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black87),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _carregarProdutos,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.shade700,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            )
          : _produtos.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inventory, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhum produto neste grupo',
                    style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _produtos.length,
              itemBuilder: (ctx, index) {
                final prod = _produtos[index];
                final imagemBytes = _converterImagem(
                  prod['imagem_thumb_bytea'],
                );
                final preco = (prod['preco'] as num?)?.toDouble() ?? 0;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 2,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade200, width: 1),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.grey.shade100,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: imagemBytes != null && imagemBytes.isNotEmpty
                            ? Image.memory(imagemBytes, fit: BoxFit.cover)
                            : Icon(
                                Icons.fastfood,
                                size: 30,
                                color: Colors.grey.shade400,
                              ),
                      ),
                    ),
                    title: Text(
                      prod['descricao'] ?? 'Produto #${prod['cod_produto']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                    subtitle: Text(
                      'R\$ ${preco.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(color: Colors.green),
                    ),
                    trailing: const Icon(
                      Icons.add_shopping_cart,
                      color: Colors.orange,
                    ),
                    onTap: () => _mostrarModalQuantidade(prod),
                  ),
                );
              },
            ),
    );
  }
}
