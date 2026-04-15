import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:app_atendimento/providers/auth_provider.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import 'dart:io';
import '../../widgets/camera_screen.dart'; // ajuste o caminho

class HistoricoPage extends StatefulWidget {
  const HistoricoPage({super.key});

  @override
  State<HistoricoPage> createState() => _HistoricoPageState();
}

class _HistoricoPageState extends State<HistoricoPage> {
  List<Map<String, dynamic>> _pedidos = [];
  bool _loading = true;
  String _filtroData = 'todos';
  int _filtroStatus = 3;

  // ==================== NOVO MÉTODO ====================
  String _getTituloFiltros() {
    String statusText = _statusMap[_filtroStatus] ?? 'Todos';
    String periodoText = _filtrosData[_filtroData] ?? 'Todos os dias';
    return '$statusText • $periodoText';
  }
  // =====================================================

  void _mostrarImagemAmpliada(Uint8List bytes) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: Stack(
            alignment: Alignment.topRight,
            children: [
              // IMAGEM COM ZOOM E PAN
              InteractiveViewer(
                panEnabled: true,
                minScale: 0.5,
                maxScale: 4.0,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    image: DecorationImage(
                      image: MemoryImage(bytes),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              // BOTÃO FECHAR
              Container(
                margin: const EdgeInsets.all(8),
                child: FloatingActionButton.small(
                  onPressed: () => Navigator.pop(context),
                  backgroundColor: Colors.white.withOpacity(0.8),
                  child: const Icon(Icons.close, color: Colors.black),
                ),
              ),
            ],
          ),
        );
      },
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

  final Map<String, String> _filtrosData = {
    'hoje': 'Hoje',
    'semana': 'Esta Semana',
    'mes': 'Este Mês',
    'todos': 'Todos os Dias',
  };

  @override
  void initState() {
    super.initState();
    _carregarHistorico();
  }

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

  String _formatarHora(dynamic hora) {
    if (hora == null) return '';

    print('🔍 _formatarHora - TIPO: ${hora.runtimeType}'); // <-- LINHA 98
    print('🔍 _formatarHora - VALOR: $hora'); // <-- LINHA 99

    try {
      // CASO 1: É o maldito objeto do Postgres
      if (hora is Map && hora.containsKey('Microseconds')) {
        int micros = hora['Microseconds'] is int
            ? hora['Microseconds']
            : int.tryParse(hora['Microseconds'].toString()) ?? 0;

        // Converte microssegundos desde meia-noite para horas e minutos
        int totalSegundos = (micros / 1000000).floor();
        int horas = (totalSegundos / 3600).floor();
        int minutos = ((totalSegundos % 3600) / 60).floor();

        return '${horas.toString().padLeft(2, '0')}:${minutos.toString().padLeft(2, '0')}';
      }

      // CASO 2: É string normal
      if (hora is String) {
        if (hora.contains('.')) {
          return hora.split('.').first.substring(0, 5);
        }
        if (hora.length >= 5) {
          return hora.substring(0, 5);
        }
      }

      return hora.toString();
    } catch (e) {
      print('❌ ERRO _formatarHora: $e'); // <-- LINHA 126
      return '';
    }
  }

  Future<void> _carregarHistorico() async {
    if (!mounted) return;
    setState(() => _loading = true);

    print('🔵 _carregarHistorico - INÍCIO');
    print(
      '🔵 _carregarHistorico - _filtroData: $_filtroData, _filtroStatus: $_filtroStatus',
    );

    try {
      // 🔥 OBTÉM O TOKEN E O CÓDIGO DO CLIENTE LOGADO
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final token = auth.token;
      final codCliente = auth.codCliente; // 🔥 NOVO

      if (codCliente == null) {
        print('⚠️ codCliente não encontrado no AuthProvider');
        _mostrarErro('Cliente não identificado. Faça login novamente.');
        return;
      }

      print('🔑 Token: $token');
      print('👤 codCliente: $codCliente'); // 🔥 NOVO

      List<String> whereConditions = ["iv.cancelado = 'N'"];
      List<dynamic> params = [];

      // 🔥 ADICIONA FILTRO POR COD_CLIENTE (usando a tabela vendas)
      whereConditions.add("v.cod_cliente = \$${params.length + 1}");
      params.add(codCliente);

      whereConditions.add("iv.status = \$${params.length + 1}");
      params.add(_filtroStatus);

      print('🔵 _carregarHistorico - params iniciais: $params');

      if (_filtroData != 'todos') {
        if (_filtroData == 'hoje') {
          whereConditions.add("DATE(iv.data_pedido) = CURRENT_DATE");
          print('🔵 _carregarHistorico - filtro HOJE aplicado');
        } else if (_filtroData == 'semana') {
          whereConditions.add(
            "iv.data_pedido >= CURRENT_DATE - INTERVAL '7 days'",
          );
          print('🔵 _carregarHistorico - filtro SEMANA aplicado');
        } else if (_filtroData == 'mes') {
          whereConditions.add(
            "iv.data_pedido >= CURRENT_DATE - INTERVAL '30 days'",
          );
          print('🔵 _carregarHistorico - filtro MÊS aplicado');
        }
      }

      String whereClause = whereConditions.join(" AND ");
      print('🔵 _carregarHistorico - whereClause: $whereClause');
      print('🔵 _carregarHistorico - params finais: $params');

      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          if (token != null) "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "query":
              '''
          SELECT 
            iv.cod_venda,
            iv.status,
            iv.data_pedido,
            iv.hora,
            iv.local,
            iv.imagem_cliente,
            iv.imagem_pedido,
            iv.imagem_pedido_2,
            iv.imagem_pedido_3,
            iv.hora_foto,
            iv.local_foto,
            iv.avaliacao,
            iv.avaliacao_observacao,
            v.data as data_venda,
            MIN(iv.cod_itens_venda) as cod_itens_venda,
            COUNT(iv.cod_itens_venda) as total_itens,
            SUM(iv.qtde) as total_quantidade,
            SUM(iv.valor_total) as valor_total_pedido,
            STRING_AGG(p.descricao, ', ' ORDER BY iv.cod_itens_venda) as produtos_nomes,
            c.nome as nome_cliente
          FROM itens_vendas iv
          JOIN produtos p ON iv.cod_produto = p.cod_produto
          JOIN vendas v ON iv.cod_venda = v.cod_venda
          JOIN clientes c ON v.cod_cliente = c.cod_cliente
          WHERE $whereClause
          GROUP BY 
            iv.cod_venda,
            iv.status,
            iv.data_pedido,
            iv.hora,
            iv.local,
            iv.imagem_cliente,
            iv.imagem_pedido,
            iv.imagem_pedido_2,
            iv.imagem_pedido_3,
            iv.hora_foto,
            iv.local_foto,
            iv.avaliacao,
            iv.avaliacao_observacao,
            v.data,
            c.nome
          ORDER BY iv.data_pedido DESC, iv.cod_venda DESC
        ''',
          "params": params,
        }),
      );

      print('📥 _carregarHistorico - Status: ${response.statusCode}');
      print('📥 _carregarHistorico - Resposta: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print(
          '✅ _carregarHistorico - Dados recebidos: ${data['data']?.length ?? 0} registros',
        );
        setState(() {
          _pedidos = List<Map<String, dynamic>>.from(data['data'] ?? []);
        });
      } else {
        print('❌ _carregarHistorico - Erro HTTP: ${response.statusCode}');
        _mostrarErro('Erro ao carregar histórico: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ _carregarHistorico - Exceção: $e');
      _mostrarErro('Erro de conexão: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
      print('🔵 _carregarHistorico - FIM');
    }
  }

  void _mostrarDetalhesPedido(Map<String, dynamic> pedido) {
    print(
      '🟡 _mostrarDetalhesPedido - cod_venda: ${pedido['cod_venda']}',
    ); // <-- LINHA 246
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _statusColors[pedido['status']]?.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '#${pedido['cod_venda']}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _statusColors[pedido['status']],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Pedido #${pedido['cod_venda']}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.black87,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _statusColors[pedido['status']]?.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _statusColors[pedido['status']] ?? Colors.grey,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      pedido['status'] == 1
                          ? Icons.access_time
                          : pedido['status'] == 2
                          ? Icons.restaurant
                          : Icons.check_circle,
                      size: 16,
                      color: _statusColors[pedido['status']],
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _statusMap[pedido['status']]!,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _statusColors[pedido['status']],
                      ),
                    ),
                  ],
                ),
              ),
              if (pedido['nome_cliente'] != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Text(
                        'Cliente: ',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          pedido['nome_cliente'].toString(),
                          style: const TextStyle(color: Colors.black87),
                        ),
                      ),
                    ],
                  ),
                ),
              // Data da venda
              // Data da venda com hora
              Row(
                children: [
                  Icon(
                    Icons.shopping_cart,
                    size: 14,
                    color: Colors.blue.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Venda: ${_formatarData(pedido['data_venda']?.toString() ?? '')}',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    Icons.access_time,
                    size: 14,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatarHora(pedido['hora']),
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              // Data de consumo (apenas a data)
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    size: 14,
                    color: Colors.orange.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Consumo: ${_formatarData(pedido['data_pedido'].toString())}',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (pedido['local'] != null)
                Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 14,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        pedido['local'].toString(),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              if (pedido['produtos_nomes'] != null &&
                  pedido['produtos_nomes'].toString().isNotEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Produtos:',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Text(
                        pedido['produtos_nomes'].toString(),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.shopping_bag, size: 14, color: Colors.blue),
                  const SizedBox(width: 6),
                  Text(
                    '${pedido['total_itens']} itens',
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    Icons.format_list_numbered,
                    size: 14,
                    color: Colors.purple,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${pedido['total_quantidade']} unidades',
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      'R\$${double.parse(pedido['valor_total_pedido'].toString()).toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildImagemDetalhe(pedido),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: Colors.orange),
            child: const Text('FECHAR'),
          ),
        ],
        actionsPadding: const EdgeInsets.only(bottom: 16, right: 16),
      ),
    );
  }

  Widget _buildImagemDetalhe(Map<String, dynamic> pedido) {
    // Imagens da produção (cozinha)
    final List<String> imagensProducao = [];
    if (pedido['imagem_pedido'] != null &&
        pedido['imagem_pedido'].toString().isNotEmpty) {
      imagensProducao.add(pedido['imagem_pedido'].toString());
    }
    if (pedido['imagem_pedido_2'] != null &&
        pedido['imagem_pedido_2'].toString().isNotEmpty) {
      imagensProducao.add(pedido['imagem_pedido_2'].toString());
    }
    if (pedido['imagem_pedido_3'] != null &&
        pedido['imagem_pedido_3'].toString().isNotEmpty) {
      imagensProducao.add(pedido['imagem_pedido_3'].toString());
    }

    // Imagem do cliente
    final imagemCliente = pedido['imagem_cliente']?.toString();
    final horaFoto = pedido['hora_foto'];
    final localFoto = pedido['local_foto']?.toString();
    final status = pedido['status'] as int?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Seção: Fotos da produção
        if (imagensProducao.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              '📸 Fotos da produção',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: imagensProducao.map((base64) {
              try {
                String cleanBase64 = base64.contains(',')
                    ? base64.split(',').last
                    : base64;
                Uint8List bytes = base64Decode(cleanBase64);
                return GestureDetector(
                  onTap: () => _mostrarImagemAmpliada(bytes),
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                      image: DecorationImage(
                        image: MemoryImage(bytes),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                );
              } catch (e) {
                return const SizedBox.shrink();
              }
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],

        // Seção: Foto do cliente
        if (imagemCliente != null && imagemCliente.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              '📱 Foto do cliente',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
          ),
          GestureDetector(
            onTap: () {
              try {
                String cleanBase64 = imagemCliente.contains(',')
                    ? imagemCliente.split(',').last
                    : imagemCliente;
                Uint8List bytes = base64Decode(cleanBase64);
                _mostrarImagemAmpliada(bytes);
              } catch (e) {
                // ignore
              }
            },
            child: Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
                image: DecorationImage(
                  image: MemoryImage(
                    base64Decode(
                      imagemCliente.contains(',')
                          ? imagemCliente.split(',').last
                          : imagemCliente,
                    ),
                  ),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (horaFoto != null || localFoto != null)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  if (horaFoto != null) ...[
                    Icon(
                      Icons.access_time,
                      size: 14,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatarHora(horaFoto),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                  if (horaFoto != null && localFoto != null)
                    const SizedBox(width: 16),
                  if (localFoto != null && localFoto.isNotEmpty) ...[
                    Icon(
                      Icons.location_on,
                      size: 14,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        localFoto,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade800,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],

        // Se não houver imagem do cliente e status for finalizado, exibe botão para tirar foto
        if ((imagemCliente == null || imagemCliente.isEmpty) &&
            status == 3) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: 150,
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.image_not_supported,
                  size: 48,
                  color: Colors.grey,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Nenhuma foto do cliente',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () async {
                    final codVenda = pedido['cod_venda'] as int?;
                    final codItensVenda = pedido['cod_itens_venda'] as int?;
                    if (codVenda == null || codItensVenda == null) {
                      _mostrarErro('Erro: dados do pedido incompletos');
                      return;
                    }

                    final sucesso = await _tirarFotoParaHistorico(
                      codVenda,
                      codItensVenda,
                    );
                    if (sucesso && mounted) {
                      Navigator.pop(context); // fecha o diálogo de detalhes
                      _mostrarDialogoAvaliacao(codVenda, codItensVenda);
                    }
                  },
                  icon: const Icon(Icons.camera_alt, size: 16),
                  label: const Text('Tirar foto'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Future<bool> _tirarFotoParaHistorico(int codVenda, int codItensVenda) async {
    print(
      '🟢 _tirarFotoParaHistorico - INÍCIO: codVenda=$codVenda, codItensVenda=$codItensVenda',
    ); // <-- LINHA 545

    try {
      File? fotoCapturada;

      await showDialog(
        context: context,
        builder: (_) => CameraScreen(
          onFotoCapturada: (File foto) {
            fotoCapturada = foto;
          },
          codItensVenda: codItensVenda,
        ),
      );

      if (fotoCapturada == null || !mounted) {
        print(
          '⚠️ _tirarFotoParaHistorico - Nenhuma foto capturada',
        ); // <-- LINHA 558
        return false;
      }

      print(
        '🟢 _tirarFotoParaHistorico - Foto capturada: ${fotoCapturada!.path}',
      ); // <-- LINHA 562

      final bytes = await fotoCapturada!.readAsBytes();
      final base64Image = base64Encode(bytes);

      final agora = DateTime.now();
      final horaAtual =
          '${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}:${agora.second.toString().padLeft(2, '0')}';
      String localFoto = await _getEnderecoAproximado();

      print(
        '🟢 _tirarFotoParaHistorico - horaAtual: $horaAtual',
      ); // <-- LINHA 572
      print(
        '🟢 _tirarFotoParaHistorico - localFoto: $localFoto',
      ); // <-- LINHA 573

      // PEGAR TOKEN DO AUTH PROVIDER
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final token = auth.token;
      print('🔑 Token (tirarFoto): $token'); // <-- LINHA 578

      final response = await http
          .post(
            Uri.parse("https://santaferefeicoes.com.br/api/exec"),
            headers: {
              "Content-Type": "application/json",
              if (token != null)
                "Authorization": "Bearer $token", // <-- LINHA 585
            },
            body: jsonEncode({
              "query": '''
              UPDATE itens_vendas 
              SET 
                imagem_cliente = decode(\$1, 'base64'),
                hora_foto = \$2::time,
                local_foto = \$3
              WHERE cod_itens_venda = \$4
                AND cancelado = 'N'
            ''',
              "params": [base64Image, horaAtual, localFoto, codItensVenda],
            }),
          )
          .timeout(const Duration(seconds: 15));

      print(
        '📥 _tirarFotoParaHistorico - Status: ${response.statusCode}',
      ); // <-- LINHA 601
      print(
        '📥 _tirarFotoParaHistorico - Resposta: ${response.body}',
      ); // <-- LINHA 602

      if (!mounted) return false;

      if (response.statusCode == 200) {
        print('✅ _tirarFotoParaHistorico - SUCESSO!'); // <-- LINHA 607
        // 🔁 Recarrega a lista do histórico automaticamente
        _carregarHistorico(); // substitua pelo nome do seu método de atualização
        _mostrarSucesso('Foto enviada com sucesso!');
        return true;
      } else {
        print(
          '❌ _tirarFotoParaHistorico - Erro HTTP: ${response.statusCode}',
        ); // <-- LINHA 613
        return false;
      }
    } on TimeoutException catch (e) {
      print('❌ _tirarFotoParaHistorico - Timeout: $e'); // <-- LINHA 616
      if (mounted) _mostrarErro('Tempo esgotado. Foto não enviada.');
      return false;
    } catch (e) {
      print('❌ _tirarFotoParaHistorico - Exceção: $e'); // <-- LINHA 620
      if (mounted) _mostrarErro('Falha no envio. Tente novamente.');
      return false;
    }
  }

  // 📍 SEMPRE RETORNA ALGO, NUNCA QUEBRA
  Future<String> _getEnderecoAproximado() async {
    print('🟢 _getEnderecoAproximado - INÍCIO'); // <-- LINHA 629
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        print('⚠️ _getEnderecoAproximado - Permissão negada'); // <-- LINHA 637
        return 'Local não identificado';
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low,
        timeLimit: const Duration(seconds: 8),
      );
      print(
        '🟢 _getEnderecoAproximado - posição: ${pos.latitude}, ${pos.longitude}',
      ); // <-- LINHA 644

      final marks = await placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      ).timeout(const Duration(seconds: 5));

      if (marks.isEmpty) {
        print(
          '⚠️ _getEnderecoAproximado - Nenhum placemark encontrado',
        ); // <-- LINHA 651
        return '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';
      }

      final p = marks.first;
      final parts = <String>[];
      if (p.street?.isNotEmpty ?? false) parts.add(p.street!);
      if (p.subLocality?.isNotEmpty ?? false) parts.add(p.subLocality!);
      if (p.locality?.isNotEmpty ?? false) parts.add(p.locality!);
      if (p.administrativeArea?.isNotEmpty ?? false)
        parts.add(p.administrativeArea!);

      print(
        '🟢 _getEnderecoAproximado - endereço: ${parts.join(', ')}',
      ); // <-- LINHA 661
      return parts.isNotEmpty
          ? parts.join(', ')
          : '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';
    } catch (e) {
      print('❌ _getEnderecoAproximado - Exceção: $e'); // <-- LINHA 666
      return 'Local não identificado';
    }
  }

  void _mostrarSucesso(String msg) {
    print('✅ _mostrarSucesso: $msg'); // <-- LINHA 671
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.green));
  }

  Widget _buildFiltroStatus() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButton<int>(
        value: _filtroStatus,
        onChanged: (int? newValue) {
          if (newValue != null) {
            print('🟡 Filtro status alterado para: $newValue'); // <-- LINHA 689
            setState(() => _filtroStatus = newValue);
            _carregarHistorico();
          }
        },
        items: _statusMap.entries.map((entry) {
          return DropdownMenuItem<int>(
            value: entry.key,
            child: Row(
              children: [
                Icon(
                  entry.key == 1
                      ? Icons.access_time
                      : entry.key == 2
                      ? Icons.restaurant
                      : Icons.check_circle,
                  size: 16,
                  color: _statusColors[entry.key],
                ),
                const SizedBox(width: 8),
                Text(
                  entry.value,
                  style: const TextStyle(color: Colors.black87),
                ),
              ],
            ),
          );
        }).toList(),
        underline: const SizedBox(),
        isExpanded: true,
        icon: const Icon(Icons.arrow_drop_down, color: Colors.black87),
        dropdownColor: Colors.white,
      ),
    );
  }

  Widget _buildFiltrosData() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: _filtrosData.entries.map((entry) {
          final isSelected = _filtroData == entry.key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(
                entry.value,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.black87,
                  fontSize: 13,
                ),
              ),
              selected: isSelected,
              onSelected: (selected) {
                print(
                  '🟡 Filtro data alterado para: ${entry.key}',
                ); // <-- LINHA 732
                setState(() => _filtroData = entry.key);
                _carregarHistorico();
              },
              selectedColor: Colors.orange,
              backgroundColor: Colors.grey.shade100,
              side: BorderSide(color: Colors.grey.shade300),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _mostrarErro(String mensagem) {
    print('❌ _mostrarErro: $mensagem'); // <-- LINHA 751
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
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Histórico de Pedidos',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _getTituloFiltros(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black87),
            onPressed: _carregarHistorico,
            tooltip: 'Atualizar',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 16, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Status do Pedido:',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                _buildFiltroStatus(),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Período:',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                _buildFiltrosData(),
              ],
            ),
          ),
          const Divider(height: 1, color: Colors.grey),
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
                          'Carregando histórico...',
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
                          Icons.history,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Nenhum pedido encontrado',
                          style: const TextStyle(
                            fontSize: 18,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Status: ${_statusMap[_filtroStatus]} • Período: ${_filtrosData[_filtroData]}',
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
                    backgroundColor: Colors.white,
                    child: ListView.builder(
                      key: const PageStorageKey<String>('historico_list'),
                      padding: const EdgeInsets.all(12),
                      itemCount: _pedidos.length,
                      itemBuilder: (context, index) {
                        final pedido = _pedidos[index];

                        String primeiroProduto = '';
                        if (pedido['produtos_nomes'] != null &&
                            pedido['produtos_nomes'].toString().isNotEmpty) {
                          List<String> produtos = pedido['produtos_nomes']
                              .toString()
                              .split(',');
                          primeiroProduto = produtos.first.trim();
                        }

                        Uint8List? _decodificarImagem(String? base64) {
                          if (base64 == null || base64.isEmpty) return null;
                          try {
                            String clean = base64.contains(',')
                                ? base64.split(',').last
                                : base64;
                            return base64Decode(clean);
                          } catch (e) {
                            return null;
                          }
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
                          child: InkWell(
                            onTap: () => _mostrarDetalhesPedido(pedido),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: _statusColors[pedido['status']]
                                              ?.withOpacity(0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: Text(
                                            '#${pedido['cod_venda']}',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color:
                                                  _statusColors[pedido['status']],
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
                                              primeiroProduto.isNotEmpty
                                                  ? 'Pedido #${pedido['cod_venda']} - $primeiroProduto'
                                                  : 'Pedido #${pedido['cod_venda']}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                                color: Colors.black87,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color:
                                                    _statusColors[pedido['status']]
                                                        ?.withOpacity(0.1),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                _statusMap[pedido['status']]!,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      _statusColors[pedido['status']],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        constraints: const BoxConstraints(
                                          maxWidth: 120,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              'R\$${double.parse(pedido['valor_total_pedido'].toString()).toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 18,
                                                color: Colors.green,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            if (pedido['local'] != null)
                                              Text(
                                                pedido['local'].toString(),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey.shade600,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.end,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Divider(
                                    color: Colors.grey.shade200,
                                    height: 1,
                                  ),
                                  const SizedBox(height: 12),
                                  if (pedido['nome_cliente'] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        children: [
                                          const Text(
                                            'Cliente: ',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              pedido['nome_cliente'].toString(),
                                              style: const TextStyle(
                                                color: Colors.black87,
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
                                      // Linha 1: Data de Consumo
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.restaurant,
                                            size: 14,
                                            color: Colors.grey.shade600,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Consumo: ${_formatarData(pedido['data_pedido'].toString())}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),

                                      // Linha 2: Data de Venda + Hora
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.receipt,
                                            size: 14,
                                            color: Colors.grey.shade600,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Venda: ${_formatarData(pedido['data_venda'].toString())}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Icon(
                                            Icons.access_time,
                                            size: 14,
                                            color: Colors.grey.shade600,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _formatarHora(pedido['hora']),
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (pedido['produtos_nomes'] != null &&
                                      pedido['produtos_nomes']
                                          .toString()
                                          .isNotEmpty)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Produtos:',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Container(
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
                                              pedido['produtos_nomes']
                                                  .toString(),
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.shopping_bag,
                                        size: 14,
                                        color: Colors.blue,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${pedido['total_itens']} itens',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Icon(
                                        Icons.format_list_numbered,
                                        size: 14,
                                        color: Colors.purple,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${pedido['total_quantidade']} unidades',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 16),

                                  // Linha com duas seções de fotos lado a lado
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Coluna Fotos Sta Fé
                                      Expanded(
                                        child: _buildSecaoFotosLadoALado(
                                          titulo: 'Imagem Sta Fé',
                                          imagens: [
                                            if (pedido['imagem_pedido'] != null)
                                              _decodificarImagem(
                                                pedido['imagem_pedido']
                                                    .toString(),
                                              ),
                                            if (pedido['imagem_pedido_2'] !=
                                                null)
                                              _decodificarImagem(
                                                pedido['imagem_pedido_2']
                                                    .toString(),
                                              ),
                                            if (pedido['imagem_pedido_3'] !=
                                                null)
                                              _decodificarImagem(
                                                pedido['imagem_pedido_3']
                                                    .toString(),
                                              ),
                                          ].whereType<Uint8List>().toList(),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      // Coluna Fotos Cliente
                                      Expanded(
                                        child: _buildSecaoFotosLadoALado(
                                          titulo: 'Imagem Cliente',
                                          imagens: [
                                            if (pedido['imagem_cliente'] !=
                                                null)
                                              _decodificarImagem(
                                                pedido['imagem_cliente']
                                                    .toString(),
                                              ),
                                          ].whereType<Uint8List>().toList(),
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 12),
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
      ),
    );
  }

  Widget _buildSecaoFotosLadoALado({
    required String titulo,
    required List<Uint8List> imagens,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 70,
          child: imagens.isEmpty
              ? _buildPlaceholder()
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: imagens.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) => _buildMiniaturaFoto(imagens[i]),
                ),
        ),
      ],
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: 70,
      height: 70,
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_not_supported,
            size: 24,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 2),
          Text(
            'Sem foto',
            style: TextStyle(fontSize: 9, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniaturaFoto(Uint8List imgBytes) {
    return GestureDetector(
      onTap: () => _mostrarFotoAmpliada(imgBytes),
      child: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
          image: DecorationImage(
            image: MemoryImage(imgBytes),
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }

  void _mostrarFotoAmpliada(Uint8List imgBytes) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(imgBytes, fit: BoxFit.contain),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _mostrarDialogoAvaliacao(int codVenda, int codItensVenda) async {
    print(
      '🟡 _mostrarDialogoAvaliacao - INÍCIO: codVenda=$codVenda, codItensVenda=$codItensVenda',
    ); // <-- LINHA 1178

    String? notaSelecionada;
    final TextEditingController obsController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            bool isNotaMenorQue5() {
              if (notaSelecionada == null) return false;
              final nota = int.tryParse(notaSelecionada!);
              return nota != null && nota < 5;
            }

            return AlertDialog(
              title: const Text('Avalie o pedido'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Gostariamos de saber sua avaliação sobre nossas refeições e atendimentos!',
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        bool selecionada =
                            notaSelecionada != null &&
                            index < int.parse(notaSelecionada!); // <-- aqui
                        return IconButton(
                          icon: Icon(
                            selecionada ? Icons.star : Icons.star_border,
                            color: Colors.amber,
                            size: 32,
                          ),
                          onPressed: () {
                            setState(() {
                              notaSelecionada = (index + 1).toString();
                            });
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    if (isNotaMenorQue5()) ...[
                      TextFormField(
                        controller: obsController,
                        decoration: const InputDecoration(
                          labelText: 'Justificativa (obrigatório)',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Por favor, justifique sua avaliação';
                          }
                          return null;
                        },
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: notaSelecionada == null
                      ? null
                      : () async {
                          final notaValor = int.tryParse(notaSelecionada!);
                          if (notaValor == null) return;
                          if (notaValor < 5) {
                            if (!formKey.currentState!.validate()) return;
                          }
                          await _enviarAvaliacao(
                            codItensVenda,
                            notaSelecionada!,
                            obsController.text.trim(),
                          );
                          if (mounted) {
                            Navigator.pop(
                              context,
                            ); // fecha diálogo de avaliação
                            _carregarHistorico(); // recarrega a lista
                          }
                        },
                  child: const Text('Confirmar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _enviarAvaliacao(
    int codItensVenda,
    String nota,
    String obs,
  ) async {
    print(
      '🟢 _enviarAvaliacao - INÍCIO: codItensVenda=$codItensVenda, nota=$nota, obs=$obs',
    ); // <-- LINHA 1266

    try {
      // PEGAR TOKEN DO AUTH PROVIDER
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final token = auth.token;
      print('🔑 Token (avaliação): $token'); // <-- LINHA 1272

      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/exec"),
        headers: {
          "Content-Type": "application/json",
          if (token != null) "Authorization": "Bearer $token", // <-- LINHA 1278
        },
        body: jsonEncode({
          "query": '''
          UPDATE itens_vendas
          SET avaliacao = \$1,
              avaliacao_observacao = \$2
          WHERE cod_itens_venda = \$3
        ''',
          "params": [nota, obs.isEmpty ? null : obs, codItensVenda],
        }),
      );

      print(
        '📥 _enviarAvaliacao - Status: ${response.statusCode}',
      ); // <-- LINHA 1290
      print(
        '📥 _enviarAvaliacao - Resposta: ${response.body}',
      ); // <-- LINHA 1291

      if (response.statusCode == 200) {
        print('✅ _enviarAvaliacao - SUCESSO!'); // <-- LINHA 1294
        _mostrarSucesso('Avaliação salva!');
      } else {
        print(
          '❌ _enviarAvaliacao - Erro HTTP: ${response.statusCode}',
        ); // <-- LINHA 1297
        _mostrarErro('Erro ao salvar avaliação');
      }
    } catch (e) {
      print('❌ _enviarAvaliacao - Exceção: $e'); // <-- LINHA 1301
      _mostrarErro('Erro de conexão: $e');
    }
  }

  // Widget auxiliar para exibir a imagem ou placeholder
  Widget _buildImagemPedido(Uint8List? imagemBytes) {
    if (imagemBytes != null && imagemBytes.isNotEmpty) {
      return Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
          image: DecorationImage(
            image: MemoryImage(imagemBytes),
            fit: BoxFit.cover,
          ),
        ),
      );
    } else {
      return Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.image_not_supported,
              size: 24,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 2),
            Text(
              'Sem foto',
              style: TextStyle(fontSize: 9, color: Colors.grey.shade500),
            ),
          ],
        ),
      );
    }
  }
}
