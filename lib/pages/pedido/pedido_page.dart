import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:app_atendimento/providers/auth_provider.dart';
import 'package:app_atendimento/services/postgres_service.dart';
import 'package:app_atendimento/providers/carrinho_provider.dart';
import 'package:badges/badges.dart' as badges;
import '../carrinho/carrinho_page.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class PedidoPage extends StatefulWidget {
  const PedidoPage({super.key});

  @override
  State<PedidoPage> createState() => _PedidoPageState();
}

class _PedidoPageState extends State<PedidoPage> {
  Map<String, dynamic>? clienteData;
  String? cidadeNome;
  String? usuarioNome;
  bool loading = true;
  bool loadingGrupos = true;
  List<Map<String, dynamic>> grupos = [];

  @override
  void initState() {
    super.initState();
    _carregarDadosCabecalho();
    _carregarTodosGrupos();
  }

  Future<void> _carregarTodosGrupos() async {
    try {
      final result = await PostgresService().executeQuery('''
        SELECT cod_grupo, descricao, imagem_bytea
        FROM grupos
        ORDER BY descricao
        ''');

      setState(() {
        grupos = List<Map<String, dynamic>>.from(result);
        loadingGrupos = false;
      });
    } catch (e) {
      setState(() => loadingGrupos = false);
    }
  }

  // Método para converter hexadecimal para bytes
  List<int> _hexToBytes(String hex) {
    final result = <int>[];
    for (int i = 0; i < hex.length; i += 2) {
      result.add(int.parse(hex.substring(i, i + 2), radix: 16));
    }
    return result;
  }

  Widget _buildGrupos() {
    if (loadingGrupos) {
      return const Center(child: CircularProgressIndicator());
    }

    if (grupos.isEmpty) {
      return Center(
        child: Text(
          'Nenhum grupo disponível',
          style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      itemCount: grupos.length,
      itemBuilder: (context, index) {
        final grupo = grupos[index];

        // CONVERSÃO do campo bytea do PostgreSQL
        Uint8List? imagemBytes;
        final dynamic imagemData = grupo['imagem_bytea'];

        if (imagemData != null) {
          try {
            if (imagemData is String) {
              final hexString = imagemData;
              if (hexString.startsWith('\\x')) {
                // PostgreSQL retorna no formato '\x89504e47...'
                imagemBytes = Uint8List.fromList(
                  _hexToBytes(hexString.substring(2)),
                );
              } else {
                // Tenta como base64
                final decoded = base64.decode(hexString);
                imagemBytes = decoded is Uint8List
                    ? decoded
                    : Uint8List.fromList(decoded);
              }
            } else if (imagemData is List<int>) {
              // Se já veio como List<int>
              imagemBytes = Uint8List.fromList(imagemData);
            } else if (imagemData is Uint8List) {
              imagemBytes = imagemData;
            }
          } catch (e) {
            print('Erro ao converter imagem: $e');
            imagemBytes = null;
          }
        }

        return InkWell(
          onTap: () {
            _navegarParaProdutos(grupo, context);
          },
          child: Card(
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 4,
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: _getCorPorIndex(index),
              ),
              child: Stack(
                children: [
                  if (imagemBytes != null && imagemBytes.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.memory(
                        imagemBytes,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          print('Erro ao carregar imagem: $error');
                          return _buildPlaceholder(grupo, index);
                        },
                      ),
                    )
                  else
                    _buildPlaceholder(grupo, index),

                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.7),
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            grupo['descricao'] ?? 'Grupo sem nome',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          if (grupo['cod_grupo'] != null)
                            Text(
                              'Código: ${grupo['cod_grupo']}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: Colors.white.withOpacity(0.9),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  if (imagemBytes == null || imagemBytes.isEmpty)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => _adicionarImagem(grupo['cod_grupo']),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(
                            Icons.add_photo_alternate,
                            size: 20,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Color _getCorPorIndex(int index) {
    final cores = [
      Colors.blue.shade700,
      Colors.green.shade700,
      Colors.orange.shade700,
      Colors.purple.shade700,
      Colors.red.shade700,
      Colors.teal.shade700,
    ];
    return cores[index % cores.length];
  }

  Widget _buildPlaceholder(Map<String, dynamic> grupo, int index) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _getCorPorIndex(index),
            _getCorPorIndex(index).withOpacity(0.8),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.group, size: 40, color: Colors.white.withOpacity(0.8)),
            const SizedBox(height: 8),
            Text(
              grupo['descricao']?.toString().substring(0, 1).toUpperCase() ??
                  'G',
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navegarParaProdutos(Map<String, dynamic> grupo, BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProdutosPage(
          codGrupo: grupo['cod_grupo'],
          nomeGrupo: grupo['descricao'],
        ),
      ),
    );
  }

  Future<void> _adicionarImagem(int codGrupo) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Adicionar imagem ao grupo $codGrupo')),
    );
  }

  Future<void> _carregarDadosCabecalho() async {
    try {
      final auth = context.read<AuthProvider>();
      final codCliente = auth.codCliente;

      final clienteResult = await PostgresService().executeQuery(
        "SELECT nome, endereco, telefone, cod_cidade, parametro_verpreco FROM clientes WHERE cod_cliente = \$1",
        [codCliente],
      );

      if (clienteResult.isEmpty) {
        setState(() => loading = false);
        return;
      }

      clienteData = clienteResult.first;

      final cidadeResult = await PostgresService().executeQuery(
        "SELECT nome FROM cidades WHERE cod_cidade = \$1",
        [clienteData!['cod_cidade']],
      );

      if (cidadeResult.isNotEmpty) {
        cidadeNome = cidadeResult.first['nome'];
      }

      // ✅ Nome do usuário direto do provider
      usuarioNome = auth.usuario;

      setState(() => loading = false);
    } catch (e) {
      print('Erro ao carregar dados do cabeçalho: $e');
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC), // cinza claro da paleta
      body: Column(
        children: [
          // -------- CABEÇALHO EM FORMATO CARD COM PALETA --------
          Container(
            margin: const EdgeInsets.all(4),
            child: Card(
              elevation: 3, // Reduzi de 4 para 3
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10), // Reduzi de 12 para 10
              ),
              shadowColor: const Color(
                0xFFBFDBFE,
              ).withOpacity(0.4), // Reduzi opacity
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10), // Reduzi de 12 para 10
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFF0F9FF), Color(0xFFE0F2FE)],
                  ),
                  border: Border.all(color: const Color(0xFFBAE6FD), width: 1),
                ),
                child: loading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: const Color(0xFF0369A1),
                          strokeWidth: 1.5, // Reduzi de 2 para 1.5
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Título do Card - MAIS COMPACTO
                          Container(
                            margin: const EdgeInsets.only(
                              bottom: 8,
                            ), // Reduzi de 12 para 8
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8, // Reduzi de 10 para 8
                                      vertical: 3, // Reduzi de 4 para 3
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0F9FF),
                                      borderRadius: BorderRadius.circular(
                                        12,
                                      ), // Reduzi de 16 para 12
                                      border: Border.all(
                                        color: const Color(0xFFBAE6FD),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      'Informações',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11, // Reduzi de 12 para 11
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF0369A1),
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(
                                    3,
                                  ), // Reduzi horizontal/vertical para all
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0369A1),
                                    borderRadius: BorderRadius.circular(
                                      6,
                                    ), // Reduzi de 8 para 6
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(
                                          0xFF0369A1,
                                        ).withOpacity(0.2), // Reduzi opacity
                                        blurRadius: 2, // Reduzi de 4 para 2
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.shopping_bag_outlined,
                                    color: Colors.white,
                                    size: 12, // Reduzi de 14 para 12
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Localização - MAIS COMPACTO
                          if (cidadeNome != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6, // Reduzi de 8 para 6
                                vertical: 4, // Reduzi de 6 para 4
                              ),
                              margin: const EdgeInsets.only(
                                bottom: 4,
                              ), // Reduzi de 6 para 4
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F9FF),
                                borderRadius: BorderRadius.circular(
                                  8,
                                ), // Reduzi de 10 para 8
                                border: Border.all(
                                  color: const Color(0xFFE0F2FE),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(
                                      3,
                                    ), // Reduzi de 4 para 3
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0369A1),
                                      borderRadius: BorderRadius.circular(
                                        6,
                                      ), // Reduzi de 8 para 6
                                    ),
                                    child: const Icon(
                                      Icons.location_on,
                                      color: Colors.white,
                                      size: 10, // Reduzi de 12 para 10
                                    ),
                                  ),
                                  const SizedBox(
                                    width: 6,
                                  ), // Reduzi de 8 para 6
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'LOCAL',
                                          style: GoogleFonts.poppins(
                                            fontSize: 7, // Reduzi de 8 para 7
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFF0369A1),
                                            letterSpacing:
                                                0.2, // Reduzi de 0.3 para 0.2
                                          ),
                                        ),
                                        const SizedBox(
                                          height: 1,
                                        ), // Reduzi de 2 para 1
                                        Text(
                                          cidadeNome!,
                                          style: GoogleFonts.poppins(
                                            fontSize:
                                                12, // Reduzi de 13 para 12
                                            fontWeight: FontWeight.w600,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Cliente - MAIS COMPACTO
                          if (clienteData != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              margin: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F9FF),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFFE0F2FE),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0369A1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.person,
                                      color: Colors.white,
                                      size: 10,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'CLIENTE',
                                          style: GoogleFonts.poppins(
                                            fontSize: 7,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFF0369A1),
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          clienteData!['nome'],
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Atendente - MAIS COMPACTO
                          if (usuarioNome != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F9FF),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFFE0F2FE),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0369A1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.account_circle,
                                      color: Colors.white,
                                      size: 10,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'ATENDENTE',
                                          style: GoogleFonts.poppins(
                                            fontSize: 7,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFF0369A1),
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          usuarioNome!,
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.black87,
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
              ),
            ),
          ),

          // -------- TÍTULO DOS GRUPOS --------
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            margin: const EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Escolha um Grupo',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFBE123C), // red 700
                    letterSpacing: -0.3,
                  ),
                ),
                // Botão com cores do botão principal
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC3B40), // botão principal
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFDC3B40).withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.category, size: 16, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        '${grupos.length} grupo${grupos.length != 1 ? 's' : ''}',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // -------- LISTA DE GRUPOS --------
          Expanded(child: _buildGrupos()),
        ],
      ),
    );
  }
}

// ============================================
// PÁGINA DE PRODUTOS
// ============================================

class ProdutosPage extends StatefulWidget {
  final int codGrupo;
  final String nomeGrupo;

  const ProdutosPage({
    super.key,
    required this.codGrupo,
    required this.nomeGrupo,
  });

  @override
  State<ProdutosPage> createState() => _ProdutosPageState();
}

class _ProdutosPageState extends State<ProdutosPage> {
  // Variáveis para controle de horários
  TimeOfDay? _horaLimite;
  String _nomeRefeicao = '';
  bool _mostrarAviso = false;
  bool _horarioPassado = false;
  String _mensagemHorario = '';

  List<Map<String, dynamic>> produtos = [];
  List<Map<String, dynamic>> funcionarios = [];
  bool loadingProdutos = true;

  Map<int, Map<String, dynamic>> dadosConsumoPorProduto =
      {}; // <-- ADICIONE ESTA LINHA

  @override
  void initState() {
    super.initState();
    _buscarHorarioLimite();
    _carregarProdutos();
  }

  // Adicione esta função se precisar
  void onCarrinhoAtualizado(List<Map<String, dynamic>> itens) {
    // Faça algo com os itens atualizados
    print('Carrinho atualizado com ${itens.length} itens');
  }

  // Adicione esta função na sua classe _ProdutosPageState, fora do método build
  Map<String, dynamic>? _getHorarioLimite(String nomeGrupo) {
    final nome = nomeGrupo.toLowerCase();

    // Mapeamento dos nomes dos grupos para os códigos (ajuste conforme seu banco)
    Map<String, String> grupoParaCodigo = {
      'café': 'CAFE',
      'cafe': 'CAFE',
      'café da manhã': 'CAFE',
      'almoco': 'ALMOCO',
      'almoço': 'ALMOCO',
      'jantar': 'JANTAR',
      'janta': 'JANTAR',
    };

    // Encontrar o código do grupo
    String? codGrupo;
    grupoParaCodigo.forEach((key, value) {
      if (nome.contains(key)) {
        codGrupo = value;
      }
    });

    return codGrupo != null ? {'cod_grupo': codGrupo} : null;
  }

  Future<void> _buscarHorarioLimite() async {
    try {
      print('Buscando horário limite para grupo: ${widget.nomeGrupo}');

      // Primeiro, buscar o código do grupo que está na tabela grupos
      final grupoResult = await PostgresService().executeQuery(
        "SELECT cod_grupo FROM grupos WHERE descricao ILIKE \$1 LIMIT 1",
        ['%${widget.nomeGrupo}%'],
      );

      if (grupoResult.isNotEmpty) {
        final codGrupo = grupoResult.first['cod_grupo'];
        print('Código do grupo encontrado: $codGrupo');

        // Buscar parâmetros do banco usando o cod_grupo
        final resultado = await PostgresService().executeQuery(
          "SELECT hora_inicio, hora_fim FROM parametros WHERE cod_grupo = \$1",
          [codGrupo],
        );

        print('Resultado da consulta: $resultado');

        if (resultado.isNotEmpty) {
          final parametro = resultado.first;
          print('Parâmetro retornado: $parametro');
          print('Tipo de hora_fim: ${parametro['hora_fim'].runtimeType}');

          // O banco está retornando um objeto com Microseconds
          dynamic horaFimData = parametro['hora_fim'];

          // Converter microssegundos para horas e minutos
          if (horaFimData is Map<String, dynamic> &&
              horaFimData['Microseconds'] != null) {
            final microsseconds = horaFimData['Microseconds'] as int;

            // Converter microssegundos para segundos
            final totalSeconds = microsseconds ~/ 1000000;

            // Calcular horas e minutos
            final horas = totalSeconds ~/ 3600;
            final minutos = (totalSeconds % 3600) ~/ 60;

            print('Horário convertido: $horas:$minutos');

            _horaLimite = TimeOfDay(hour: horas, minute: minutos);
            _mostrarAviso = true;
            _nomeRefeicao = widget.nomeGrupo;

            // Calcular se horário já passou
            final agora = DateTime.now();
            final horarioLimite = DateTime(
              agora.year,
              agora.month,
              agora.day,
              _horaLimite!.hour,
              _horaLimite!.minute,
            );

            _horarioPassado = agora.isAfter(horarioLimite);

            // Criar mensagem
            final formatador = DateFormat('dd/MM/yyyy');

            if (_horarioPassado) {
              final amanha = DateTime(agora.year, agora.month, agora.day + 1);
              _mensagemHorario =
                  '⏰ O horário para pedidos de $_nomeRefeicao de hoje (${formatador.format(agora)}) encerrou às ${_horaLimite!.hour.toString().padLeft(2, '0')}:${_horaLimite!.minute.toString().padLeft(2, '0')}. Agora você pode fazer pedidos para ${formatador.format(amanha)} ou datas posteriores.';
            } else {
              final falta = horarioLimite.difference(agora);
              final horasFaltam = falta.inHours;
              final minutosFaltam = falta.inMinutes % 60;

              if (horasFaltam > 0) {
                _mensagemHorario =
                    '✅ Você pode fazer pedidos de $_nomeRefeicao para hoje (${formatador.format(agora)}) até ${_horaLimite!.hour.toString().padLeft(2, '0')}:${_horaLimite!.minute.toString().padLeft(2, '0')}. Faltam ${horasFaltam}h ${minutosFaltam}min.';
              } else if (minutosFaltam > 0) {
                _mensagemHorario =
                    '⚠️ Atenção! O horário para $_nomeRefeicao de hoje encerra às ${_horaLimite!.hour.toString().padLeft(2, '0')}:${_horaLimite!.minute.toString().padLeft(2, '0')}. Faltam apenas ${minutosFaltam}min!';
              } else {
                _mensagemHorario =
                    '⏰ O horário para $_nomeRefeicao de hoje encerrou agora! Faça pedidos para amanhã.';
              }
            }

            setState(() {});
            return;
          }
        }
      }

      // Se chegou aqui, não encontrou ou não conseguiu processar
      // Usar horários padrão
      _usarHorariosPadrao();
    } catch (e) {
      print('Erro ao buscar horário limite: $e');
      // Usar horários padrão em caso de erro
      _usarHorariosPadrao();
    }
  }

  // Método auxiliar para usar horários padrão (APENAS UMA VEZ NA CLASSE)
  void _usarHorariosPadrao() {
    print('Usando horários padrão para ${widget.nomeGrupo}');

    final nome = widget.nomeGrupo.toLowerCase();
    TimeOfDay? horarioPadrao;

    if (nome.contains('café') ||
        nome.contains('cafe') ||
        nome.contains('café da manhã')) {
      horarioPadrao = const TimeOfDay(hour: 8, minute: 59);
    } else if (nome.contains('almoço') || nome.contains('almoco')) {
      horarioPadrao = const TimeOfDay(hour: 12, minute: 59);
    } else if (nome.contains('jantar') || nome.contains('janta')) {
      horarioPadrao = const TimeOfDay(hour: 20, minute: 29);
    }

    if (horarioPadrao != null) {
      _horaLimite = horarioPadrao;
      _mostrarAviso = true;
      _nomeRefeicao = widget.nomeGrupo;

      final agora = DateTime.now();
      final horarioLimite = DateTime(
        agora.year,
        agora.month,
        agora.day,
        _horaLimite!.hour,
        _horaLimite!.minute,
      );

      _horarioPassado = agora.isAfter(horarioLimite);

      final formatador = DateFormat('dd/MM/yyyy');

      if (_horarioPassado) {
        final amanha = DateTime(agora.year, agora.month, agora.day + 1);
        _mensagemHorario =
            '⏰ O horário para pedidos de $_nomeRefeicao de hoje (${formatador.format(agora)}) encerrou às ${_horaLimite!.hour.toString().padLeft(2, '0')}:${_horaLimite!.minute.toString().padLeft(2, '0')}. Agora você pode fazer pedidos para ${formatador.format(amanha)} ou datas posteriores.';
      } else {
        final falta = horarioLimite.difference(agora);
        final horas = falta.inHours;
        final minutos = falta.inMinutes % 60;

        if (horas > 0) {
          _mensagemHorario =
              '✅ Você pode fazer pedidos de $_nomeRefeicao para hoje (${formatador.format(agora)}) até ${_horaLimite!.hour.toString().padLeft(2, '0')}:${_horaLimite!.minute.toString().padLeft(2, '0')}. Faltam ${horas}h ${minutos}min.';
        } else if (minutos > 0) {
          _mensagemHorario =
              '⚠️ Atenção! O horário para $_nomeRefeicao de hoje encerra às ${_horaLimite!.hour.toString().padLeft(2, '0')}:${_horaLimite!.minute.toString().padLeft(2, '0')}. Faltam apenas ${minutos}min!';
        } else {
          _mensagemHorario =
              '⏰ O horário para $_nomeRefeicao de hoje encerrou agora! Faça pedidos para amanhã.';
        }
      }

      setState(() {});
    }
  }

  Future<String?> _obterLocalizacaoCliente() async {
    try {
      // Verifica se os serviços de localização estão habilitados
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return 'Serviço de localização desabilitado';
      }

      // Verifica permissão
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return 'Permissão de localização negada';
        }
      }
      if (permission == LocationPermission.deniedForever) {
        return 'Permissão de localização permanentemente negada';
      }

      // Pega a posição atual
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      // Faz reverse geocoding
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isEmpty) return null;

      Placemark place = placemarks.first;

      // Monta o endereço completo
      String endereco =
          '${place.street}, ${place.subLocality}, ${place.locality}, ${place.administrativeArea}, ${place.postalCode}';

      return endereco;
    } catch (e) {
      print('Erro ao obter localização: $e');
      return null;
    }
  }

  void _salvarFuncionariosConsumo(
    int codProduto,
    List<int> funcionariosSelecionados,
    List<Map<String, dynamic>> funcionarios,
  ) {
    print('Salvando funcionários consumo:');
    print('Produto: $codProduto');
    print('Funcionários selecionados: $funcionariosSelecionados');

    // Obter nomes dos funcionários selecionados
    final nomesSelecionados = funcionariosSelecionados.map((id) {
      final funcionario = funcionarios.firstWhere(
        (f) => f['cod_funcionario'] == id,
        orElse: () => {'nome': 'Desconhecido'},
      );
      return funcionario['nome'];
    }).toList();

    print('Nomes: $nomesSelecionados');

    // Aqui você pode implementar a lógica para salvar no banco de dados
    // Exemplo:
    // funcionariosConsumoList.add({
    //   'cod_produto': codProduto,
    //   'funcionarios_ids': funcionariosSelecionados,
    //   'funcionarios_nomes': nomesSelecionados,
    //   'data_registro': DateTime.now().toIso8601String(),
    // });

    // Mostrar confirmação
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              funcionariosSelecionados.isEmpty
                  ? 'Nenhum funcionário selecionado'
                  : '${funcionariosSelecionados.length} funcionário(s) selecionado(s)',
            ),
          ],
        ),
        backgroundColor: Colors.orange.shade600,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // FUNÇÃO PARA ADICIONAR AO CARRINHO (VERSÃO SIMPLIFICADA)
  void _adicionarAoCarrinho(
    Map<String, dynamic> produto,
    int quantidade,
    double preco,
  ) {
    final dadosSalvos = dadosConsumoPorProduto[produto['cod_produto']];

    context.read<CarrinhoProvider>().adicionarItem(
      produto: {
        ...produto,
        'data_pedido': dadosSalvos != null
            ? dadosSalvos['data_pedido']
            : DateTime.now().toIso8601String(),
        'local': dadosSalvos != null ? dadosSalvos['local'] : null,
        'observacao': dadosSalvos != null ? dadosSalvos['observacao'] : null,
        'funcionarios': [],
      },
      quantidade: quantidade,
      preco: preco,
      codGrupo: widget.codGrupo,
      nomeGrupo: widget.nomeGrupo,
    );

    final total = preco * quantidade;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$quantidade x R\$${preco.toStringAsFixed(2)} = '
          'R\$${total.toStringAsFixed(2)}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _carregarProdutos() async {
    try {
      final result = await PostgresService().executeQuery(
        '''
        SELECT p.cod_produto, p.descricao, p.preco
        FROM produtos p
        WHERE p.cod_grupo = \$1
        ORDER BY p.descricao
        ''',
        [widget.codGrupo],
      );

      setState(() {
        produtos = List<Map<String, dynamic>>.from(result);
        loadingProdutos = false;
      });
    } catch (e) {
      setState(() => loadingProdutos = false);
    }
  }

  Future<void> _carregarFuncionarios() async {
    try {
      final result = await PostgresService().executeQuery('''
      SELECT cod_funcionario, nome
      FROM funcionarios
      ORDER BY nome
      ''');
      setState(() {
        funcionarios = List<Map<String, dynamic>>.from(result);
      });
    } catch (e) {
      setState(() => funcionarios = []);
      print('Erro ao carregar funcionários: $e');
    }
  }

  Widget _buildProdutoCard(Map<String, dynamic> produto, BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final bool podeVerPreco = authProvider.podeVerPreco;

    // CONVERSÃO da imagem do produto (se houver)
    Uint8List? imagemBytes;
    final dynamic imagemData = produto['imagem_thumb_bytea'];

    if (imagemData != null) {
      try {
        if (imagemData is String && imagemData.startsWith('\\x')) {
          final hex = imagemData.substring(2);
          final bytes = <int>[];
          for (int i = 0; i < hex.length; i += 2) {
            bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
          }
          imagemBytes = Uint8List.fromList(bytes);
        } else if (imagemData is List<int>) {
          imagemBytes = Uint8List.fromList(imagemData);
        }
      } catch (e) {
        imagemBytes = null;
      }
    }

    final double preco =
        double.tryParse(produto['preco']?.toString() ?? '0') ?? 0;
    final int codProduto = produto['cod_produto'];
    final carrinho = context.watch<CarrinhoProvider>();
    final int quantidadeNoCarrinho = carrinho.quantidadeItem(codProduto);
    final bool jaNoCarrinho = quantidadeNoCarrinho > 0;

    // CORES BASEADAS NA SUA PALETA
    final Color primaryColor = const Color(0xFFDC3B40);
    final Color primaryTextColor = const Color(0xFFBE123C);
    final Color primaryBgColor = const Color(0xFFFEF2F2);
    final Color primaryBorderColor = const Color(0xFFFECACA);

    final Color activeColor = const Color(0xFF10B981);
    final Color activeTextColor = const Color(0xFF047857);
    final Color activeBgColor = const Color(0xFFECFDF5);
    final Color activeBorderColor = const Color(0xFFD1FAE5);

    final Color blueTextColor = const Color(0xFF0369A1);
    final Color blueBgColor = const Color(0xFFF0F9FF);
    final Color blueBorderColor = const Color(0xFFE0F2FE);

    final Color grayTextColor = const Color(0xFF334155);
    final Color grayBgColor = const Color(0xFFF1F5F9);
    final Color grayBorderColor = const Color(0xFFE2E8F0);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: jaNoCarrinho ? activeBorderColor : grayBorderColor,
            width: jaNoCarrinho ? 2 : 1,
          ),
        ),
        color: jaNoCarrinho ? activeBgColor : Colors.white,
        shadowColor: primaryBorderColor.withOpacity(0.3),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // COLUNA ESQUERDA com imagem e botões inferiores
                Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // IMAGEM DO PRODUTO
                        Container(
                          width: 75,
                          height: 75,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: grayBgColor,
                            border: Border.all(
                              color: jaNoCarrinho
                                  ? activeBorderColor
                                  : grayBorderColor,
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 3,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: imagemBytes != null && imagemBytes.isNotEmpty
                                ? Image.memory(
                                    imagemBytes,
                                    width: 75,
                                    height: 75,
                                    fit: BoxFit.cover,
                                  )
                                : Center(
                                    child: Icon(
                                      _getIconByProductId(
                                        produto['cod_produto'] ?? 0,
                                      ),
                                      size: 35,
                                      color: grayTextColor,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        // BOTÕES INFERIORES ESQUERDA
                        SizedBox(
                          width: 75,
                          child: Column(
                            children: [
                              // BOTÃO DADOS CONSUMO
                              SizedBox(
                                width: double.infinity,
                                child: TextButton(
                                  onPressed: () {
                                    _mostrarDadosConsumo(context, produto);
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 3,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                      side: BorderSide(
                                        color: jaNoCarrinho
                                            ? blueBorderColor
                                            : activeBorderColor,
                                        width: 1.5,
                                      ),
                                    ),
                                    backgroundColor: jaNoCarrinho
                                        ? blueBgColor
                                        : activeBgColor,
                                  ),
                                  child: Text(
                                    'Dados Consumo',
                                    style: GoogleFonts.poppins(
                                      fontSize: 7,
                                      fontWeight: FontWeight.w500,
                                      color: jaNoCarrinho
                                          ? blueTextColor
                                          : activeTextColor,
                                      height: 1.1,
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),

                              const SizedBox(height: 3),

                              // BOTÃO FUNCIONÁRIO CONSUMO
                              SizedBox(
                                width: double.infinity,
                                child: TextButton(
                                  onPressed: () {
                                    _mostrarFuncionarioConsumo(
                                      context,
                                      produto,
                                    );
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 3,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                      side: BorderSide(
                                        color: jaNoCarrinho
                                            ? blueBorderColor
                                            : activeBorderColor,
                                        width: 1.5,
                                      ),
                                    ),
                                    backgroundColor: jaNoCarrinho
                                        ? blueBgColor
                                        : activeBgColor,
                                  ),
                                  child: Text(
                                    'Funcionário',
                                    style: GoogleFonts.poppins(
                                      fontSize: 7,
                                      fontWeight: FontWeight.w500,
                                      color: jaNoCarrinho
                                          ? blueTextColor
                                          : activeTextColor,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // BADGE COM A QUANTIDADE (se já estiver no carrinho)
                    if (jaNoCarrinho)
                      Positioned(
                        top: -4,
                        right: -4,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: activeColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white, width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: activeColor.withOpacity(0.3),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              quantidadeNoCarrinho.toString(),
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(width: 12),

                // INFORMAÇÕES DO PRODUTO
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // NOME DO PRODUTO
                      Text(
                        produto['descricao'] ?? 'Produto',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 6),

                      // PREÇO - SÓ MOSTRA SE PODE VER
                      if (podeVerPreco) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // PREÇO
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: primaryBgColor,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: primaryBorderColor),
                              ),
                              child: Text(
                                'R\$${preco.toStringAsFixed(2)}',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: primaryTextColor,
                                ),
                              ),
                            ),

                            const SizedBox(width: 6),

                            // INDICADOR "JÁ NO CARRINHO" (Pill verde)
                            if (jaNoCarrinho)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: activeBgColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: activeBorderColor,
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle,
                                      size: 10,
                                      color: activeTextColor,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'No carrinho',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: activeTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],

                      // UNIDADE (Pill cinza)
                      if (produto['unidade'] != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: grayBgColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: grayBorderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 10,
                                color: grayTextColor,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Unidade: ${produto['unidade']}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    color: grayTextColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),

                      // QUANTIDADE NO CARRINHO (se já estiver)
                      if (jaNoCarrinho)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: activeBgColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: activeBorderColor,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shopping_cart_checkout,
                                size: 12,
                                color: activeTextColor,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  podeVerPreco
                                      ? 'Qtd: $quantidadeNoCarrinho • Total: R\$${(preco * quantidadeNoCarrinho).toStringAsFixed(2)}'
                                      : 'Qtd: $quantidadeNoCarrinho',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: activeTextColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 10),

                      // BOTÃO ADICIONAR AO CARRINHO
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            _mostrarDialogQuantidade(context, produto, preco);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: jaNoCarrinho
                                ? activeColor
                                : primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 2,
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 12,
                            ),
                            shadowColor: primaryColor.withOpacity(0.3),
                          ),
                          icon: Icon(
                            jaNoCarrinho ? Icons.edit : Icons.add_shopping_cart,
                            size: 18,
                            color: Colors.white,
                          ),
                          label: Flexible(
                            child: Text(
                              jaNoCarrinho
                                  ? 'Alterar Quantidade'
                                  : 'Adicionar ao Carrinho',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _mostrarDadosConsumo(
    BuildContext context,
    Map<String, dynamic> produto,
  ) async {
    final int codProduto = produto['cod_produto'];

    final carrinho = context.read<CarrinhoProvider>();

    // Busca dados iniciais:
    // 1) primeiro do carrinho (Provider)
    // 2) depois do mapa local temporário
    Map<String, dynamic>? dadosIniciais;

    final itemNoCarrinho = carrinho.itens.firstWhere(
      (item) => item['cod_produto'] == codProduto,
      orElse: () => {},
    );

    if (itemNoCarrinho.isNotEmpty) {
      dadosIniciais = itemNoCarrinho;
    } else if (dadosConsumoPorProduto.containsKey(codProduto)) {
      dadosIniciais = dadosConsumoPorProduto[codProduto];
    }

    // Carrega os locais de entrega do banco
    List<Map<String, dynamic>> locaisEntrega = [];
    String? localSelecionado;

    try {
      final PostgresService postgresService = PostgresService();
      locaisEntrega = await postgresService.executeQuery(
        "SELECT descricao, cod_cidade, numero, bairro, obs FROM clientes_cobranca ORDER BY descricao",
      );
    } catch (e) {
      print('Erro ao carregar locais de entrega: $e');
      locaisEntrega = [
        {
          'descricao': 'Fazenda Principal',
          'numero': 'S/N',
          'bairro': 'Zona Rural',
        },
        {'descricao': 'Galpão de Estoque', 'numero': '100', 'bairro': 'Centro'},
      ];
    }

    // ✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅
    // DETERMINAR A DATA MÍNIMA PERMITIDA
    // ✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅✅

    DateTime dataMinimaPermitida;

    // Se já passou do horário limite, a data mínima é AMANHÃ
    if (_horarioPassado) {
      final agora = DateTime.now();
      dataMinimaPermitida = DateTime(agora.year, agora.month, agora.day + 1);
      print(
        'Horário já passou. Data mínima permitida: ${DateFormat('dd/MM/yyyy').format(dataMinimaPermitida)}',
      );
    } else {
      // Se ainda não passou do horário, pode ser hoje
      dataMinimaPermitida = DateTime.now();
      print(
        'Horário ainda não passou. Data mínima permitida: ${DateFormat('dd/MM/yyyy').format(dataMinimaPermitida)}',
      );
    }

    showDialog(
      context: context,
      builder: (context) {
        // Controller da observação
        final TextEditingController observacaoController =
            TextEditingController(
              text: dadosIniciais != null
                  ? dadosIniciais['observacao'] ?? ''
                  : '',
            );

        // Valor inicial do local
        String localInicial = dadosIniciais != null
            ? dadosIniciais['local'] ?? ''
            : '';

        // Tenta encontrar o local inicial na lista
        if (localInicial.isNotEmpty) {
          final localExistente = locaisEntrega.firstWhere((local) {
            final enderecoCompleto =
                "${local['descricao']}, ${local['numero']} - ${local['bairro']}";
            return enderecoCompleto == localInicial;
          }, orElse: () => {});
          if (localExistente.isNotEmpty) {
            localSelecionado = localInicial;
          }
        }

        // DECLARAÇÃO DA DATA AQUI (ANTES do StatefulBuilder)
        DateTime dataPedido;
        if (dadosIniciais != null && dadosIniciais['data_pedido'] != null) {
          final dataSalva = DateTime.parse(dadosIniciais['data_pedido']);
          // Verifica se a data salva é anterior à data mínima permitida
          if (dataSalva.isBefore(dataMinimaPermitida)) {
            dataPedido = dataMinimaPermitida;
            print(
              'Data salva anterior à mínima. Ajustando para: ${DateFormat('dd/MM/yyyy').format(dataPedido)}',
            );
          } else {
            dataPedido = dataSalva;
          }
        } else {
          dataPedido = dataMinimaPermitida;
        }

        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: double.infinity,
                  maxHeight: MediaQuery.of(context).size.height * 0.9,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Cabeçalho - Pill vermelho (padrão)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2), // primaryBgColor
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFFECACA),
                              width: 1.5,
                            ), // primaryBorderColor
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.feed,
                                color: Color(0xFFBE123C),
                                size: 22,
                              ), // primaryTextColor
                              const SizedBox(width: 8),
                              Text(
                                'Dados Consumo',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(
                                    0xFFBE123C,
                                  ), // primaryTextColor
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // INFO DO PRODUTO - Pill azul (em rota)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0F9FF), // blueBgColor
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFE0F2FE),
                              width: 1.5,
                            ), // blueBorderColor
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFE0F2FE),
                                  ), // blueBorderColor
                                ),
                                child: Icon(
                                  Icons.shopping_bag,
                                  color: const Color(0xFF0369A1),
                                  size: 18,
                                ), // blueTextColor
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Produto:',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: const Color(
                                          0xFF0369A1,
                                        ).withOpacity(0.7), // blueTextColor
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 4,
                                    ), // Adicionei um pequeno espaçamento
                                    Text(
                                      produto['descricao'] ?? 'Produto',
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(
                                          0xFF0369A1,
                                        ), // blueTextColor
                                      ),
                                      maxLines:
                                          3, // Mudei de 1 para 3 linhas máximas
                                      overflow: TextOverflow
                                          .ellipsis, // Se ainda não couber, mostra "..."
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // DATA DO PEDIDO - Pill verde (ativo/portal) COM AVISO SE HORÁRIO PASSOU
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _horarioPassado
                                ? const Color(
                                    0xFFFFFBEB,
                                  ) // Laranja claro se horário passou
                                : const Color(
                                    0xFFECFDF5,
                                  ), // Verde claro se ainda disponível
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _horarioPassado
                                  ? const Color(0xFFFEF3C7) // Borda laranja
                                  : const Color(0xFFD1FAE5), // Borda verde
                              width: 1.5,
                            ), // activeBorderColor
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _horarioPassado
                                        ? Icons
                                              .warning_amber_rounded // Ícone de aviso
                                        : Icons.calendar_today, // Ícone normal
                                    color: _horarioPassado
                                        ? const Color(
                                            0xFF92400E,
                                          ) // Laranja escuro
                                        : const Color(0xFF047857), // Verde
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Data do Pedido:',
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            color: _horarioPassado
                                                ? const Color(
                                                    0xFF92400E,
                                                  ).withOpacity(0.7)
                                                : const Color(
                                                    0xFF047857,
                                                  ).withOpacity(0.7),
                                          ),
                                        ),
                                        Text(
                                          DateFormat(
                                            'dd/MM/yyyy',
                                          ).format(dataPedido),
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: _horarioPassado
                                                ? const Color(0xFF92400E)
                                                : const Color(0xFF047857),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: _horarioPassado
                                            ? const Color(0xFFFEF3C7)
                                            : const Color(0xFFD1FAE5),
                                      ),
                                    ),
                                    child: TextButton(
                                      onPressed: () async {
                                        final DateTime?
                                        dataSelecionada = await showDatePicker(
                                          context: context,
                                          locale: const Locale('pt', 'BR'),
                                          initialDate: dataPedido,
                                          firstDate:
                                              dataMinimaPermitida, // Data mínima baseada no horário
                                          lastDate: DateTime.now().add(
                                            const Duration(days: 365),
                                          ),
                                        );
                                        if (dataSelecionada != null) {
                                          setState(
                                            () => dataPedido = dataSelecionada,
                                          );
                                        }
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor: _horarioPassado
                                            ? const Color(0xFF92400E)
                                            : const Color(0xFF047857),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                      ),
                                      child: Text(
                                        'Alterar',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              // AVISO SE HORÁRIO JÁ PASSOU
                              if (_horarioPassado)
                                Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFBEB),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: const Color(0xFFFDE68A),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.info_outline,
                                        size: 14,
                                        color: const Color(0xFF92400E),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'O horário para hoje já passou. Você só pode fazer pedidos para datas futuras.',
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            color: const Color(0xFF92400E),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Campo LOCAL com Dropdown (SELECT)
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFDA4AF).withOpacity(
                                  0.2,
                                ), // inputRingColor - AGORA NÃO É CONSTANTE
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Local de Entrega',
                              labelStyle: GoogleFonts.poppins(
                                color: const Color(0xFF0369A1), // blueTextColor
                                fontWeight: FontWeight.w500,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: const Color(0xFFE0F2FE),
                                  width: 1.5,
                                ), // blueBorderColor
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: const Color(
                                    0xFFFB7185,
                                  ).withOpacity(0.6),
                                  width: 2,
                                ), // inputFocusBorderColor
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: const Color(0xFFE0F2FE),
                                  width: 1.5,
                                ), // blueBorderColor
                              ),
                              prefixIcon: Container(
                                margin: const EdgeInsets.all(8),
                                child: const Icon(
                                  Icons.location_on,
                                  color: Color(0xFF0369A1),
                                  size: 20,
                                ), // blueTextColor
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 16,
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: Theme(
                                data: Theme.of(context).copyWith(
                                  brightness: Brightness.light,
                                  canvasColor:
                                      Colors.white, // FUNDO do menu aberto
                                  cardColor: Colors.white,
                                  dialogBackgroundColor: Colors.white,
                                  textTheme: Theme.of(context).textTheme.apply(
                                    bodyColor: Colors.black,
                                    displayColor: Colors.black,
                                  ),
                                ),
                                child: DropdownButton<String>(
                                  value: localSelecionado,
                                  isExpanded: true,
                                  isDense: false,
                                  menuMaxHeight: 300,
                                  dropdownColor: Colors
                                      .white, // <- fundo branco do dropdown
                                  icon: const Icon(
                                    Icons.arrow_drop_down,
                                    color: Color(0xFF0369A1),
                                  ),
                                  iconSize: 24,
                                  elevation: 8,
                                  borderRadius: BorderRadius.circular(12),
                                  hint: Text(
                                    'Selecione um local',
                                    style: GoogleFonts.poppins(
                                      color: const Color(
                                        0xFF334155,
                                      ).withOpacity(0.7),
                                    ),
                                  ),
                                  onChanged: (String? novoLocal) {
                                    setState(() {
                                      localSelecionado = novoLocal;
                                    });
                                  },
                                  items: [
                                    DropdownMenuItem<String>(
                                      value: '',
                                      child: Text(
                                        'Nenhum local selecionado',
                                        style: GoogleFonts.poppins(
                                          color: const Color(0xFF334155),
                                        ),
                                      ),
                                    ),
                                    ...locaisEntrega.map((local) {
                                      final enderecoCompleto =
                                          "${local['descricao']}, ${local['numero']} - ${local['bairro']}";
                                      return DropdownMenuItem<String>(
                                        value: enderecoCompleto,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              local['descricao'] ??
                                                  'Sem descrição',
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: const Color(0xFF0369A1),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              "${local['numero']} - ${local['bairro']}",
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                color: const Color(0xFF334155),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Campo para digitar outro local (aparece se selecionar "Outro local...")
                        if (localSelecionado == 'OUTRO')
                          const SizedBox(height: 16),
                        if (localSelecionado == 'OUTRO')
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFDA4AF).withOpacity(
                                    0.2,
                                  ), // inputRingColor - AGORA NÃO É CONSTANTE
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: TextField(
                              autofocus: true,
                              decoration: InputDecoration(
                                labelText: 'Digite o local',
                                labelStyle: GoogleFonts.poppins(
                                  color: const Color(
                                    0xFF0369A1,
                                  ), // blueTextColor
                                  fontWeight: FontWeight.w500,
                                ),
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: const Color(0xFFE0F2FE),
                                    width: 1.5,
                                  ), // blueBorderColor
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: const Color(
                                      0xFFFB7185,
                                    ).withOpacity(0.6),
                                    width: 2,
                                  ), // inputFocusBorderColor
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: const Color(0xFFE0F2FE),
                                    width: 1.5,
                                  ), // blueBorderColor
                                ),
                                prefixIcon: Container(
                                  margin: const EdgeInsets.all(8),
                                  child: const Icon(
                                    Icons.edit_location,
                                    color: Color(0xFF0369A1),
                                    size: 20,
                                  ), // blueTextColor
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                  horizontal: 16,
                                ),
                              ),
                              style: GoogleFonts.poppins(
                                color: const Color(0xFF0369A1),
                              ), // blueTextColor
                              onChanged: (value) {
                                setState(() {
                                  localSelecionado = value;
                                });
                              },
                            ),
                          ),

                        const SizedBox(height: 16),

                        // Campo OBSERVAÇÃO
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFDA4AF).withOpacity(
                                  0.2,
                                ), // inputRingColor - AGORA NÃO É CONSTANTE
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: observacaoController,
                            autofocus: false,
                            maxLines: 3,
                            decoration: InputDecoration(
                              labelText: 'Observação',
                              labelStyle: GoogleFonts.poppins(
                                color: const Color(0xFF0369A1), // blueTextColor
                                fontWeight: FontWeight.w500,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: const Color(0xFFE0F2FE),
                                  width: 1.5,
                                ), // blueBorderColor
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: const Color(
                                    0xFFFB7185,
                                  ).withOpacity(0.6),
                                  width: 2,
                                ), // inputFocusBorderColor
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: const Color(0xFFE0F2FE),
                                  width: 1.5,
                                ), // blueBorderColor
                              ),
                              prefixIcon: Container(
                                margin: const EdgeInsets.all(8),
                                child: const Icon(
                                  Icons.notes,
                                  color: Color(0xFF0369A1),
                                  size: 20,
                                ), // blueTextColor
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 16,
                                horizontal: 16,
                              ),
                              alignLabelWithHint: true,
                            ),
                            style: GoogleFonts.poppins(
                              color: const Color(0xFF0369A1),
                            ), // blueTextColor
                          ),
                        ),

                        const SizedBox(height: 16),

                        // RESUMO DOS DADOS PREENCHIDOS - Pill azul (em rota)
                        if ((localSelecionado != null &&
                                localSelecionado!.isNotEmpty &&
                                localSelecionado != 'OUTRO') ||
                            observacaoController.text.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F9FF), // blueBgColor
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE0F2FE),
                                width: 1.5,
                              ), // blueBorderColor
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.summarize,
                                      color: Color(0xFF0369A1),
                                      size: 16,
                                    ), // blueTextColor
                                    const SizedBox(width: 6),
                                    Text(
                                      'Resumo dos Dados:',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(
                                          0xFF0369A1,
                                        ), // blueTextColor
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (localSelecionado != null &&
                                    localSelecionado!.isNotEmpty &&
                                    localSelecionado != 'OUTRO')
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.location_on,
                                          size: 12,
                                          color: Color(0xFF0369A1),
                                        ), // blueTextColor
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Local: $localSelecionado',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              color: const Color(
                                                0xFF0369A1,
                                              ), // blueTextColor
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (observacaoController.text.isNotEmpty)
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(top: 2),
                                        child: Icon(
                                          Icons.notes,
                                          size: 12,
                                          color: Color(0xFF0369A1),
                                        ), // blueTextColor
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Obs: ${observacaoController.text}',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: const Color(
                                              0xFF0369A1,
                                            ), // blueTextColor
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),

                        const SizedBox(height: 16),

                        // Botões
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ), // grayBorderColor
                                ),
                                child: TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(
                                      0xFF334155,
                                    ), // grayTextColor
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    'Cancelar',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFFDC3B40,
                                      ).withOpacity(0.3), // primaryColor
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: () {
                                    String localFinal = '';
                                    if (localSelecionado == 'OUTRO') {
                                      // Pega o texto digitado
                                      localFinal = localSelecionado ?? '';
                                    } else {
                                      localFinal = localSelecionado ?? '';
                                    }

                                    _salvarDadosConsumo(
                                      codProduto,
                                      localFinal,
                                      observacaoController.text,
                                      dataPedido,
                                    );
                                    Navigator.pop(context);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(
                                      0xFFDC3B40,
                                    ), // primaryColor
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.save, size: 18),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Salvar',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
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
              ),
            );
          },
        );
      },
    );
  }

  void _salvarDadosConsumo(
    int codProduto,
    String local,
    String observacao,
    DateTime dataPedido,
  ) {
    context.read<CarrinhoProvider>().salvarDadosConsumo(
      codProduto,
      local,
      observacao,
      dataPedido,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: const [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text('Dados salvos!'),
          ],
        ),
        backgroundColor: Color(0xFF10B981),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
      ),
    );
  }

  Future<void> _mostrarFuncionarioConsumo(
    BuildContext context,
    Map<String, dynamic> produto,
  ) async {
    print(
      '🔵 [FuncionarioConsumo] Iniciando para produto: ${produto['descricao']}',
    );
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final codCliente = authProvider.codCliente;
    print('🔵 [FuncionarioConsumo] codCliente: $codCliente');

    if (codCliente == null) {
      print('🔴 [FuncionarioConsumo] Erro: codCliente nulo');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cliente não identificado'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    List<Map<String, dynamic>> funcionarios = [];
    List<int> funcionariosSelecionados = [];
    bool selecionarTodos = false;

    try {
      print('🔵 [FuncionarioConsumo] Executando query...');
      final postgresService = PostgresService();
      funcionarios = await postgresService.executeQuery(
        '''
      SELECT 
        cod_usuario AS cod_funcionario, 
        nome 
      FROM usuarios 
      WHERE cod_cliente = \$1 
        AND consumidor = 'S' 
      ORDER BY nome
      ''',
        [codCliente],
      );
      print(
        '🟢 [FuncionarioConsumo] Query executada com sucesso. Funcionários carregados: ${funcionarios.length}',
      );
      print('🟢 [FuncionarioConsumo] Dados: $funcionarios');
    } catch (e) {
      print('🔴 [FuncionarioConsumo] Erro ao carregar funcionários: $e');
      funcionarios = [];
    }

    final int codProduto = produto['cod_produto'];
    print('🔵 [FuncionarioConsumo] codProduto: $codProduto');

    funcionariosSelecionados = context
        .read<CarrinhoProvider>()
        .getFuncionariosSelecionados(codProduto);
    print(
      '🔵 [FuncionarioConsumo] Selecionados inicialmente: $funcionariosSelecionados',
    );

    selecionarTodos =
        funcionarios.isNotEmpty &&
        funcionariosSelecionados.length == funcionarios.length;
    print('🔵 [FuncionarioConsumo] selecionarTodos: $selecionarTodos');

    try {
      showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: double.infinity,
                  maxHeight: MediaQuery.of(context).size.height * 0.9,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // CABEÇALHO
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFFEF3C7),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.people,
                                color: Color(0xFF92400E),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Funcionários Consumo',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF92400E),
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // INFO DO PRODUTO
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFFEF3C7),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFFEF3C7),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.shopping_bag,
                                  color: Color(0xFF92400E),
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Produto:',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        color: const Color(
                                          0xFF92400E,
                                        ).withOpacity(0.7),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      produto['descricao'] ?? 'Produto',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF92400E),
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // SELETOR TODOS
                        if (funcionarios.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Row(
                              children: [
                                Transform.scale(
                                  scale: 1.0,
                                  child: Checkbox(
                                    value: selecionarTodos,
                                    onChanged: (bool? value) {
                                      setState(() {
                                        selecionarTodos = value ?? false;
                                        if (selecionarTodos) {
                                          funcionariosSelecionados =
                                              funcionarios
                                                  .map(
                                                    (f) =>
                                                        f['cod_funcionario']
                                                            as int,
                                                  )
                                                  .toList();
                                        } else {
                                          funcionariosSelecionados.clear();
                                        }
                                      });
                                    },
                                    activeColor: const Color(0xFFF59E0B),
                                    checkColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Selecionar Todos',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFFF59E0B),
                                    ),
                                  ),
                                  child: Text(
                                    '${funcionariosSelecionados.length}/${funcionarios.length}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        const SizedBox(height: 12),

                        // LISTA DE FUNCIONÁRIOS
                        if (funcionarios.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.people_outline,
                                  size: 40,
                                  color: Color(0xFFCBD5E1),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Nenhum funcionário disponível',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Column(
                            children: funcionarios.map((funcionario) {
                              final isSelected = funcionariosSelecionados
                                  .contains(funcionario['cod_funcionario']);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFFFFFBEB)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFFF59E0B)
                                        : const Color(0xFFE2E8F0),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      setState(() {
                                        if (isSelected) {
                                          funcionariosSelecionados.remove(
                                            funcionario['cod_funcionario'],
                                          );
                                        } else {
                                          funcionariosSelecionados.add(
                                            funcionario['cod_funcionario'],
                                          );
                                        }
                                        selecionarTodos =
                                            funcionarios.isNotEmpty &&
                                            funcionariosSelecionados.length ==
                                                funcionarios.length;
                                      });
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? const Color(0xFFFEF3C7)
                                                  : const Color(0xFFF1F5F9),
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: Border.all(
                                                color: isSelected
                                                    ? const Color(0xFFF59E0B)
                                                    : const Color(0xFFCBD5E1),
                                              ),
                                            ),
                                            child: Center(
                                              child: Text(
                                                (funcionario['nome'] as String)
                                                        .isNotEmpty
                                                    ? funcionario['nome'][0]
                                                    : '?',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: isSelected
                                                      ? const Color(0xFF92400E)
                                                      : const Color(0xFF475569),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  funcionario['nome'] ??
                                                      'Sem nome',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                    color: isSelected
                                                        ? const Color(
                                                            0xFF92400E,
                                                          )
                                                        : const Color(
                                                            0xFF1E293B,
                                                          ),
                                                  ),
                                                  overflow:
                                                      TextOverflow.visible,
                                                  maxLines: 2,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Transform.scale(
                                            scale: 1.1,
                                            child: Checkbox(
                                              value: isSelected,
                                              onChanged: (bool? value) {
                                                setState(() {
                                                  if (value == true) {
                                                    funcionariosSelecionados.add(
                                                      funcionario['cod_funcionario'],
                                                    );
                                                  } else {
                                                    funcionariosSelecionados.remove(
                                                      funcionario['cod_funcionario'],
                                                    );
                                                  }
                                                  selecionarTodos =
                                                      funcionarios.isNotEmpty &&
                                                      funcionariosSelecionados
                                                              .length ==
                                                          funcionarios.length;
                                                });
                                              },
                                              activeColor: const Color(
                                                0xFFF59E0B,
                                              ),
                                              checkColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),

                        const SizedBox(height: 12),

                        // RESUMO DOS SELECIONADOS
                        if (funcionariosSelecionados.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(12),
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
                                      Icons.checklist,
                                      color: Color(0xFF92400E),
                                      size: 14,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Funcionários Selecionados:',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  children: funcionariosSelecionados.map((id) {
                                    final funcionario = funcionarios.firstWhere(
                                      (f) => f['cod_funcionario'] == id,
                                      orElse: () => {'nome': 'Desconhecido'},
                                    );
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: const Color(0xFFF59E0B),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 16,
                                            height: 16,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEF3C7),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Center(
                                              child: Text(
                                                (funcionario['nome'] as String)
                                                        .isNotEmpty
                                                    ? funcionario['nome'][0]
                                                    : '?',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold,
                                                  color: const Color(
                                                    0xFF92400E,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              funcionario['nome']?.split(
                                                    ' ',
                                                  )[0] ??
                                                  'Func.',
                                              style: GoogleFonts.poppins(
                                                fontSize: 10,
                                                color: const Color(0xFF92400E),
                                                fontWeight: FontWeight.w500,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),

                        const SizedBox(height: 16),

                        // BOTÕES
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF334155),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    'Cancelar',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFFDC3B40,
                                      ).withOpacity(0.3),
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: () {
                                    print(
                                      '🟢 [FuncionarioConsumo] Botão Salvar pressionado',
                                    );

                                    // 🔥 CORREÇÃO: Extrair os nomes dos funcionários selecionados
                                    final nomesSelecionados =
                                        funcionariosSelecionados
                                            .map((id) {
                                              final funcionario = funcionarios
                                                  .firstWhere(
                                                    (f) =>
                                                        f['cod_funcionario'] ==
                                                        id,
                                                    orElse: () => {'nome': ''},
                                                  );
                                              return funcionario['nome']
                                                      ?.toString() ??
                                                  '';
                                            })
                                            .where((nome) => nome.isNotEmpty)
                                            .toList();

                                    // Atualizar provider com os 3 argumentos
                                    context
                                        .read<CarrinhoProvider>()
                                        .atualizarFuncionarios(
                                          codProduto,
                                          funcionariosSelecionados,
                                          nomesSelecionados,
                                        );

                                    print(
                                      '🟢 [FuncionarioConsumo] Atualizado no provider com nomes: $nomesSelecionados',
                                    );

                                    _salvarFuncionariosConsumo(
                                      codProduto,
                                      funcionariosSelecionados,
                                      funcionarios,
                                    );
                                    print(
                                      '🟢 [FuncionarioConsumo] _salvarFuncionariosConsumo executado',
                                    );

                                    Navigator.pop(context);
                                    print(
                                      '🟢 [FuncionarioConsumo] Diálogo fechado',
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFDC3B40),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.save, size: 18),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Salvar',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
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
              ),
            );
          },
        ),
      );
      print('🟢 [FuncionarioConsumo] showDialog chamado com sucesso');
    } catch (e) {
      print('🔴 [FuncionarioConsumo] Erro ao mostrar diálogo: $e');
    }
  }

  void _mostrarDialogQuantidade(
    BuildContext context,
    Map<String, dynamic> produto,
    double preco,
  ) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final bool podeVerPreco = authProvider.podeVerPreco;

    int quantidade = 1;
    final TextEditingController qtdController = TextEditingController(
      text: '1',
    );

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            final Color primaryRed = const Color(0xFFDC3B40);
            final Color lightRedBg = const Color(0xFFFEF2F2);
            final Color lightRedBorder = const Color(0xFFFECACA);
            final Color neutralGray = const Color(0xFF6B7280);
            final Color lightGrayBg = const Color(0xFFF9FAFB);
            final Color lightGrayBorder = const Color(0xFFE5E7EB);
            final Color darkText = const Color(0xFF111827);
            final Color white = Colors.white;

            return Dialog(
              backgroundColor: white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: double.infinity,
                  maxHeight: MediaQuery.of(context).size.height * 0.9,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // TÍTULO DO PRODUTO
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: lightGrayBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: lightGrayBorder,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            produto['descricao'] ?? 'Produto',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: darkText,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),

                        // APENAS EXIBE ESPAÇO SE PODE VER PREÇO
                        if (podeVerPreco) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: lightRedBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: primaryRed.withOpacity(0.3),
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              'R\$${preco.toStringAsFixed(2)}',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: primaryRed,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ] else ...[
                          const SizedBox(height: 16),
                        ],

                        // LABEL QUANTIDADE
                        Text(
                          'Quantidade',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: neutralGray,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // CONTROLE DE QUANTIDADE
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // BOTÃO MENOS
                            Container(
                              decoration: BoxDecoration(
                                color: lightGrayBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: lightGrayBorder),
                              ),
                              child: IconButton(
                                icon: Icon(Icons.remove, color: neutralGray),
                                onPressed: () {
                                  if (quantidade > 1) {
                                    setState(() {
                                      quantidade--;
                                      qtdController.text = quantidade
                                          .toString();
                                    });
                                  }
                                },
                              ),
                            ),

                            // CAMPO DE QUANTIDADE
                            Container(
                              width: 100,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: primaryRed.withOpacity(0.2),
                                  width: 1.5,
                                ),
                                color: white,
                              ),
                              child: TextField(
                                controller: qtdController,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: darkText,
                                ),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide.none,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                onChanged: (value) {
                                  final v = int.tryParse(value);
                                  if (v != null && v > 0) {
                                    setState(() => quantidade = v);
                                  }
                                },
                              ),
                            ),

                            // BOTÃO MAIS
                            Container(
                              decoration: BoxDecoration(
                                color: primaryRed,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: primaryRed,
                                  width: 1.5,
                                ),
                              ),
                              child: IconButton(
                                icon: Icon(Icons.add, color: white),
                                onPressed: () {
                                  setState(() {
                                    quantidade++;
                                    qtdController.text = quantidade.toString();
                                  });
                                },
                              ),
                            ),
                          ],
                        ),

                        // APENAS MOSTRA TOTAL SE PODE VER PREÇO
                        if (podeVerPreco) ...[
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: lightGrayBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: lightGrayBorder),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Total:',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: darkText,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'R\$${(preco * quantidade).toStringAsFixed(2)}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: darkText,
                                      ),
                                      maxLines: 1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ] else ...[
                          // Quando não mostra preço, ajusta o espaçamento para os botões
                          const SizedBox(height: 36),
                        ],

                        // BOTÕES
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // BOTÃO CANCELAR
                            Expanded(
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: lightGrayBorder),
                                ),
                                child: TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  style: TextButton.styleFrom(
                                    foregroundColor: neutralGray,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    'Cancelar',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),

                            // BOTÃO ADICIONAR
                            Expanded(
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: primaryRed.withOpacity(0.3),
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.pop(dialogContext);
                                    _adicionarAoCarrinho(
                                      produto,
                                      quantidade,
                                      preco,
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryRed,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.add_shopping_cart,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Adicionar',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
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
              ),
            );
          },
        );
      },
    );
  }

  // Função auxiliar para ícones
  IconData _getIconByProductId(int id) {
    final icons = [
      Icons.fastfood,
      Icons.local_drink,
      Icons.cake,
      Icons.icecream,
      Icons.restaurant,
      Icons.coffee,
      Icons.bakery_dining,
      Icons.lunch_dining,
    ];
    return icons[id % icons.length];
  }

  void _abrirCarrinho(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CarrinhoPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final carrinho = context.watch<CarrinhoProvider>();

    // CORES DA PALETA
    final Color primaryColor = const Color(0xFFDC3B40);
    final Color grayTextColor = const Color(0xFF334155);
    final Color grayBgColor = const Color(0xFFF1F5F9);
    final Color blueTextColor = const Color(0xFF0369A1);
    final Color greenColor = const Color(0xFF10B981);

    // Verificar se é jantar
    final bool isJantar =
        widget.nomeGrupo.toLowerCase().contains('jantar') ||
        widget.nomeGrupo.toLowerCase().contains('janta');

    return Scaffold(
      appBar: AppBar(
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F9FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE0F2FE)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.nomeGrupo,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: blueTextColor,
                ),
              ),
              if (_mostrarAviso && _horarioPassado)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                ),
            ],
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 2,
        actions: [
          badges.Badge(
            position: badges.BadgePosition.topEnd(top: 8, end: 8),
            badgeContent: Text(
              '${carrinho.itens.length}',
              style: const TextStyle(color: Colors.white, fontSize: 10),
            ),
            showBadge: carrinho.itens.isNotEmpty,
            badgeStyle: const badges.BadgeStyle(badgeColor: Color(0xFFDC3B40)),
            child: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.shopping_cart_outlined,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              onPressed: () {
                _abrirCarrinho(context);
              },
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      backgroundColor: grayBgColor,
      body: loadingProdutos
          ? Center(
              child: CircularProgressIndicator(
                color: primaryColor,
                strokeWidth: 2.5,
              ),
            )
          : produtos.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 80,
                    color: grayTextColor.withOpacity(0.4),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhum produto disponível',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      color: grayTextColor.withOpacity(0.7),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // AVISO DE HORÁRIO (para grupos com horário limite)
                if (_mostrarAviso)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _horarioPassado
                          ? const Color(
                              0xFFFFFBEB,
                            ) // Laranja claro (horário passado)
                          : (isJantar
                                ? const Color(0xFFFEF2F2)
                                : const Color(
                                    0xFFECFDF5,
                                  )), // Jantar: rosa claro, outros: verde claro
                      border: Border(
                        bottom: BorderSide(
                          color: _horarioPassado
                              ? const Color(0xFFFEF3C7) // Borda laranja
                              : (isJantar
                                    ? const Color(0xFFFECACA)
                                    : const Color(
                                        0xFFD1FAE5,
                                      )), // Jantar: borda rosa, outros: borda verde
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _horarioPassado
                              ? Icons.warning_amber_rounded
                              : (isJantar
                                    ? Icons.nightlight_round
                                    : Icons.access_time_rounded),
                          size: 20,
                          color: _horarioPassado
                              ? const Color(0xFF92400E) // Laranja escuro
                              : (isJantar
                                    ? const Color(0xFFDC3B40)
                                    : const Color(
                                        0xFF047857,
                                      )), // Jantar: vermelho, outros: verde
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _mensagemHorario,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: _horarioPassado
                                  ? const Color(0xFF92400E)
                                  : (isJantar
                                        ? const Color(0xFFDC3B40)
                                        : const Color(0xFF047857)),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Contador de produtos - Pill azul
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(
                        color: const Color(0xFFE2E8F0),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE0F2FE)),
                        ),
                        child: Text(
                          '${produtos.length} produto${produtos.length != 1 ? 's' : ''}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: blueTextColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFD1FAE5)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle,
                              size: 12,
                              color: Color(0xFF047857),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Disponíveis',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: const Color(0xFF047857),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: produtos.length,
                    itemBuilder: (context, index) {
                      return _buildProdutoCard(produtos[index], context);
                    },
                  ),
                ),
              ],
            ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _abrirCarrinho(context);
        },
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        elevation: 4,
        child: badges.Badge(
          position: badges.BadgePosition.topEnd(top: -8, end: -8),
          badgeContent: Text(
            '${carrinho.itens.length}',
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
          showBadge: carrinho.itens.isNotEmpty,
          badgeStyle: const badges.BadgeStyle(badgeColor: Color(0xFFBE123C)),
          child: const Icon(Icons.shopping_cart_outlined, size: 26),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}
