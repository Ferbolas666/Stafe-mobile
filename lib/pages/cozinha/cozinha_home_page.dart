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

  Future<void> _carregarPedidos() async {
    if (!mounted) return;

    setState(() => _loading = true);

    try {
      // Obtém o token do AuthProvider
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;

      if (token == null || token.isEmpty) {
        // Se não houver token, redireciona para o login
        if (mounted) {
          _mostrarErro('Sessão expirada. Faça login novamente.');
          Navigator.pushReplacementNamed(context, AppRoutes.login);
        }
        return;
      }

      final response = await http.post(
        Uri.parse("https://santaferefeicoes.com.br/api/query"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token", // Token no cabeçalho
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
  c.nome as nome_cliente,
  v.data as data_venda
FROM itens_vendas iv
JOIN produtos p ON iv.cod_produto = p.cod_produto
JOIN vendas v ON iv.cod_venda = v.cod_venda
JOIN clientes c ON v.cod_cliente = c.cod_cliente
WHERE iv.cancelado = 'N'
  AND iv.status = \$1
ORDER BY iv.data_pedido DESC, iv.cod_itens_venda DESC
        ''',
          "params": [_statusFilter],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _pedidos = List<Map<String, dynamic>>.from(data['data'] ?? []);
        });
      } else if (response.statusCode == 401) {
        // Token inválido ou expirado
        if (mounted) {
          _mostrarErro('Sessão inválida. Faça login novamente.');
          // Opcional: limpar token e redirecionar
          authProvider.logout(); // supondo que exista um método logout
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
    // Se for finalizar (status 3), abre a câmera
    if (novoStatus == 3) {
      _tirarFotoParaPedido(codItensVenda);
      return;
    }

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
                    Text(
                      entry.value,
                      style: const TextStyle(color: Colors.black87),
                    ),
                  ],
                ),
              );
            }).toList(),
            icon: const Icon(Icons.filter_list, color: Colors.white),
            color: Colors.white,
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
      body: _loading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.orange.shade700),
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
                    style: const TextStyle(fontSize: 18, color: Colors.black54),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Os itens aparecerão aqui automaticamente',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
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
                  final codItensVenda = item['cod_itens_venda'] as int;
                  final temFotos =
                      (_fotosPorItem[codItensVenda]?.isNotEmpty ?? false);

                  // Formatar valor
                  String formatarValor(double valor) {
                    return valor.toStringAsFixed(2).replaceAll('.', ',');
                  }

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 2,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.shade200, width: 1),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Cabeçalho com identificador do ITEM (cod_itens_venda)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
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
                                          fontWeight: FontWeight.bold,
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
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Pedido #${item['cod_venda']}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _statusColors[status]
                                              ?.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          _statusMap[status]!,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: _statusColors[status],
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
                                  // BOTÃO PARA REABRIR MODAL DE FOTOS (se houver fotos)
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
                                    onPressed: () => _verDetalhesPedido(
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
                                          _atualizarStatus(codItensVenda, 2),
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
                                          _tirarFotoParaPedido(codItensVenda),
                                      tooltip: 'Tirar foto e finalizar',
                                    ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),
                          Divider(color: Colors.grey.shade200, height: 1),
                          const SizedBox(height: 12),

                          // Nome do cliente
                          if (item['nome_cliente'] != null)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Cliente: ${item['nome_cliente']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: Colors.black87,
                                ),
                              ),
                            ),

                          // Produto
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                                    borderRadius: BorderRadius.circular(6),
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

                          // Informações detalhadas do item
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Quantidade
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 4),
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

                              // Valor unitário
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 4),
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

                              // Valor total do item
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 4),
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
                                        color: Colors.green.shade800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Local
                              if (item['local'] != null &&
                                  item['local'].toString().isNotEmpty)
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 4),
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

                              // Observação
                              if (item['obs_item'] != null &&
                                  item['obs_item'].toString().isNotEmpty)
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.note,
                                        size: 14,
                                        color: Colors.amber.shade800,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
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

                              // Data da venda (quando o pedido foi feito)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 4),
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

                              // Data para envio (data_pedido do item)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 8),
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

                          // Botão para finalizar (quando em produção)
                          if (isEmProducao) const SizedBox(height: 12),
                          if (isEmProducao)
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    _tirarFotoParaPedido(codItensVenda),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                icon: const Icon(Icons.camera_alt, size: 18),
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
      floatingActionButton: FloatingActionButton(
        onPressed: _carregarPedidos,
        backgroundColor: Colors.orange.shade700,
        foregroundColor: Colors.white,
        elevation: 2,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
