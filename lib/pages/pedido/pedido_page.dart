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
                                          'EMPRESA',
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
                                          'USUÁRIO',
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

  void _salvarFuncionariosConsumo({
    required int codProduto,
    required List<int> idsCampo,
    required List<String> nomesCampo,
    required List<int> idsRestaurante,
    required List<String> nomesRestaurante,
  }) {
    print('Salvando funcionários consumo para produto $codProduto');
    print('Campo: $idsCampo -> $nomesCampo');
    print('Restaurante: $idsRestaurante -> $nomesRestaurante');

    // Garante que o mapa para este produto exista
    if (dadosConsumoPorProduto[codProduto] == null) {
      dadosConsumoPorProduto[codProduto] = {};
    }

    // Agora podemos atribuir com segurança
    dadosConsumoPorProduto[codProduto]!['funcionarios_campo_ids'] = idsCampo;
    dadosConsumoPorProduto[codProduto]!['funcionarios_campo_nomes'] =
        nomesCampo;
    dadosConsumoPorProduto[codProduto]!['funcionarios_restaurante_ids'] =
        idsRestaurante;
    dadosConsumoPorProduto[codProduto]!['funcionarios_restaurante_nomes'] =
        nomesRestaurante;

    final total = idsCampo.length + idsRestaurante.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              total == 0
                  ? 'Nenhum funcionário selecionado'
                  : 'Campo: ${idsCampo.length} | Restaurante: ${idsRestaurante.length}',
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

  void _adicionarAoCarrinho(
    Map<String, dynamic> produto,
    int quantidade,
    double preco,
  ) {
    final dados = dadosConsumoPorProduto[produto['cod_produto']] ?? {};

    // Recupera as listas de funcionários salvas separadamente
    final idsCampo = dados['funcionarios_campo_ids'] as List<int>? ?? [];
    final nomesCampo = dados['funcionarios_campo_nomes'] as List<String>? ?? [];
    final idsRestaurante =
        dados['funcionarios_restaurante_ids'] as List<int>? ?? [];
    final nomesRestaurante =
        dados['funcionarios_restaurante_nomes'] as List<String>? ?? [];

    // Agora adiciona ao carrinho passando todos os campos
    context.read<CarrinhoProvider>().adicionarItem(
      produto: {
        ...produto,
        'data_pedido': dados['data_pedido'] ?? DateTime.now().toIso8601String(),
        'local': dados['local'],
        'observacao': dados['observacao'],
        'horario_consumo': dados['horario_consumo'],
        // Campos de funcionários separados
        'funcionarios_campo': idsCampo,
        'funcionarios_campo_nomes': nomesCampo,
        'funcionarios_restaurante': idsRestaurante,
        'funcionarios_restaurante_nomes': nomesRestaurante,
        // Campos antigos (opcional, para compatibilidade)
        'funcionarios': [...idsCampo, ...idsRestaurante],
        'funcionarios_nomes': [...nomesCampo, ...nomesRestaurante],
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
          '$quantidade x R\$${preco.toStringAsFixed(2)} = R\$${total.toStringAsFixed(2)}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _carregarProdutos() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final int codCliente = authProvider.codCliente ?? 0;

    try {
      final result = await PostgresService().executeQuery(
        '''
      SELECT 
        p.cod_produto, 
        p.descricao, 
        COALESCE(ppc.preco_produto, p.preco) AS preco,
        p.campo_ou_restaurante,
        p.imagem_thumb_bytea,
        p.cod_produto_erp
      FROM produtos p
      LEFT JOIN preco_produto_cliente ppc 
        ON ppc.cod_produto = p.cod_produto AND ppc.cod_cliente = \$2
      WHERE p.cod_grupo = \$1
      ORDER BY p.descricao
      ''',
        [widget.codGrupo, codCliente],
      );

      setState(() {
        produtos = List<Map<String, dynamic>>.from(result);
        loadingProdutos = false;
      });
    } catch (e) {
      print('Erro ao carregar produtos: $e');
      setState(() => loadingProdutos = false);
    }
  }

  Uint8List? _converterImagemBytea(dynamic imagemData) {
    if (imagemData == null) return null;
    try {
      if (imagemData is Uint8List) return imagemData;
      if (imagemData is List<int>) return Uint8List.fromList(imagemData);
      if (imagemData is String) {
        String str = imagemData.trim();
        if (str.startsWith('\\x')) {
          String hex = str.substring(2).replaceAll(RegExp(r'\s'), '');
          if (hex.length % 2 != 0) hex = '0$hex';
          final bytes = <int>[];
          for (int i = 0; i < hex.length; i += 2) {
            bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
          }
          return Uint8List.fromList(bytes);
        } else {
          if (str.contains(',')) str = str.split(',').last;
          while (str.length % 4 != 0) str += '=';
          return base64Decode(str);
        }
      }
      return null;
    } catch (e) {
      print('Erro ao converter imagem: $e');
      return null;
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

    // Formatação de moeda brasileira
    final NumberFormat realFormat = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    );

    // CONVERSÃO da imagem do produto (usando função robusta)
    Uint8List? imagemBytes = _converterImagemBytea(
      produto['imagem_thumb_bytea'],
    );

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
                  clipBehavior: Clip.none,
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
                                    _mostrarDadosConsumo(
                                      context,
                                      produto,
                                      authProvider.codCliente!,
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
                        top: -8,
                        right: -8,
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
                                fontSize: 11,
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
                                realFormat.format(preco),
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
                                      ? 'Qtd: $quantidadeNoCarrinho • Total: ${realFormat.format(preco * quantidadeNoCarrinho)}'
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
                            _mostrarDialogQuantidade(
                              context,
                              produto,
                              preco,
                              quantidadeAtual: quantidadeNoCarrinho,
                            );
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
    int codCliente,
  ) async {
    final int codProduto = produto['cod_produto'];
    final int tipo =
        produto['campo_ou_restaurante'] ?? 0; // 0 = Campo, 1 = Restaurante
    final bool mostrarLocal =
        (tipo == 0); // Só mostra endereço/horário/obs se for Campo

    final carrinho = context.read<CarrinhoProvider>();

    // Busca dados iniciais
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

    // Lista de locais (só carrega se for necessário – Campo)
    List<Map<String, dynamic>> locaisEntrega = [];
    String? localSelecionado;

    if (mostrarLocal) {
      try {
        final PostgresService postgresService = PostgresService();
        locaisEntrega = await postgresService.executeQuery(
          "SELECT descricao, cod_cidade, numero, bairro, obs FROM clientes_cobranca WHERE cod_cliente = \$1 ORDER BY descricao",
          [codCliente],
        );
      } catch (e) {
        print('Erro ao carregar locais de entrega: $e');
        locaisEntrega = [];
      }
    }

    // Data mínima permitida
    DateTime dataMinimaPermitida;
    if (_horarioPassado) {
      final agora = DateTime.now();
      dataMinimaPermitida = DateTime(agora.year, agora.month, agora.day + 1);
      print(
        'Horário já passou. Data mínima: ${DateFormat('dd/MM/yyyy').format(dataMinimaPermitida)}',
      );
    } else {
      dataMinimaPermitida = DateTime.now();
      print(
        'Horário ainda não passou. Data mínima: ${DateFormat('dd/MM/yyyy').format(dataMinimaPermitida)}',
      );
    }

    showDialog(
      context: context,
      builder: (context) {
        final TextEditingController observacaoController =
            TextEditingController(
              text: dadosIniciais != null
                  ? dadosIniciais['observacao'] ?? ''
                  : '',
            );

        // Inicializa local selecionado se houver dados salvos e se estamos mostrando local
        if (mostrarLocal &&
            dadosIniciais != null &&
            dadosIniciais['local'] != null) {
          final localInicial = dadosIniciais['local'] as String;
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
        }

        DateTime dataPedido;
        if (dadosIniciais != null && dadosIniciais['data_pedido'] != null) {
          final dataSalva = DateTime.parse(dadosIniciais['data_pedido']);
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

        // Horário só é relevante se for Campo
        String? horarioSelecionado;
        if (mostrarLocal &&
            dadosIniciais != null &&
            dadosIniciais['horario_consumo'] != null) {
          horarioSelecionado = dadosIniciais['horario_consumo'];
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
                        // Cabeçalho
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
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFBE123C),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Info do produto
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
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFE0F2FE),
                                  ),
                                ),
                                child: Icon(
                                  Icons.shopping_bag,
                                  color: const Color(0xFF0369A1),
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
                                        fontSize: 11,
                                        color: const Color(
                                          0xFF0369A1,
                                        ).withOpacity(0.7),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      produto['descricao'] ?? 'Produto',
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF0369A1),
                                      ),
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Data do pedido (sempre visível)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _horarioPassado
                                ? const Color(0xFFFFFBEB)
                                : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _horarioPassado
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFFD1FAE5),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _horarioPassado
                                        ? Icons.warning_amber_rounded
                                        : Icons.calendar_today,
                                    color: _horarioPassado
                                        ? const Color(0xFF92400E)
                                        : const Color(0xFF047857),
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
                                        final DateTime? dataSelecionada =
                                            await showDatePicker(
                                              context: context,
                                              locale: const Locale('pt', 'BR'),
                                              initialDate: dataPedido,
                                              firstDate: dataMinimaPermitida,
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

                        // ============================================================
                        // CAMPOS EXCLUSIVOS PARA CAMPO (mostrarLocal == true)
                        // ============================================================
                        if (mostrarLocal) ...[
                          const SizedBox(height: 16),

                          // Local de Entrega
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFDA4AF,
                                  ).withOpacity(0.2),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Local de Entrega',
                                labelStyle: GoogleFonts.poppins(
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
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: const Color(
                                      0xFFFB7185,
                                    ).withOpacity(0.6),
                                    width: 2,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE0F2FE),
                                    width: 1.5,
                                  ),
                                ),
                                prefixIcon: Container(
                                  margin: const EdgeInsets.all(8),
                                  child: const Icon(
                                    Icons.location_on,
                                    color: Color(0xFF0369A1),
                                    size: 20,
                                  ),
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
                                    canvasColor: Colors.white,
                                    cardColor: Colors.white,
                                    dialogBackgroundColor: Colors.white,
                                    textTheme: Theme.of(context).textTheme
                                        .apply(
                                          bodyColor: Colors.black,
                                          displayColor: Colors.black,
                                        ),
                                  ),
                                  child: DropdownButton<String>(
                                    value: localSelecionado,
                                    isExpanded: true,
                                    isDense: false,
                                    menuMaxHeight: 300,
                                    dropdownColor: Colors.white,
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
                                      const DropdownMenuItem<String>(
                                        value: '',
                                        child: Text('Nenhum local selecionado'),
                                      ),
                                      ...locaisEntrega.map((local) {
                                        final enderecoCompleto =
                                            "${local['descricao']}, ${local['numero']} - ${local['bairro']}";
                                        return DropdownMenuItem<String>(
                                          value: enderecoCompleto,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8.0,
                                            ),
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
                                                    color: const Color(
                                                      0xFF0369A1,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  "${local['numero']} - ${local['bairro']}",
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 12,
                                                    color: const Color(
                                                      0xFF334155,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Horário de Consumo
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFDA4AF,
                                  ).withOpacity(0.2),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Horário de Consumo',
                                labelStyle: GoogleFonts.poppins(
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
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: const Color(
                                      0xFFFB7185,
                                    ).withOpacity(0.6),
                                    width: 2,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE0F2FE),
                                    width: 1.5,
                                  ),
                                ),
                                prefixIcon: Container(
                                  margin: const EdgeInsets.all(8),
                                  child: const Icon(
                                    Icons.access_time,
                                    color: Color(0xFF0369A1),
                                    size: 20,
                                  ),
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
                                    canvasColor: Colors.white,
                                    cardColor: Colors.white,
                                    dialogBackgroundColor: Colors.white,
                                    textTheme: Theme.of(context).textTheme
                                        .apply(
                                          bodyColor: Colors.black,
                                          displayColor: Colors.black,
                                        ),
                                  ),
                                  child: DropdownButton<String>(
                                    value: horarioSelecionado,
                                    isExpanded: true,
                                    isDense: false,
                                    menuMaxHeight: 300,
                                    dropdownColor: Colors.white,
                                    icon: const Icon(
                                      Icons.arrow_drop_down,
                                      color: Color(0xFF0369A1),
                                    ),
                                    iconSize: 24,
                                    elevation: 8,
                                    borderRadius: BorderRadius.circular(12),
                                    hint: Text(
                                      'Selecione um horário',
                                      style: GoogleFonts.poppins(
                                        color: const Color(
                                          0xFF334155,
                                        ).withOpacity(0.7),
                                      ),
                                    ),
                                    onChanged: (String? novoHorario) {
                                      horarioSelecionado = novoHorario;
                                      setState(() {});
                                    },
                                    items: [
                                      const DropdownMenuItem<String>(
                                        value: '',
                                        child: Text(
                                          'Nenhum horário selecionado',
                                        ),
                                      ),
                                      ...[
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
                                      ].map((horario) {
                                        return DropdownMenuItem<String>(
                                          value: horario,
                                          child: Text(
                                            horario,
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              color: const Color(0xFF0369A1),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Observação
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFDA4AF,
                                  ).withOpacity(0.2),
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
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: const Color(
                                      0xFFFB7185,
                                    ).withOpacity(0.6),
                                    width: 2,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE0F2FE),
                                    width: 1.5,
                                  ),
                                ),
                                prefixIcon: Container(
                                  margin: const EdgeInsets.all(8),
                                  child: const Icon(
                                    Icons.notes,
                                    color: Color(0xFF0369A1),
                                    size: 20,
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                  horizontal: 16,
                                ),
                                alignLabelWithHint: true,
                              ),
                              style: GoogleFonts.poppins(
                                color: const Color(0xFF0369A1),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Resumo dos dados (apenas para Campo)
                          if ((localSelecionado != null &&
                                  localSelecionado!.isNotEmpty) ||
                              (horarioSelecionado != null &&
                                  horarioSelecionado!.isNotEmpty) ||
                              observacaoController.text.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F9FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE0F2FE),
                                  width: 1.5,
                                ),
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
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Resumo dos Dados:',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF0369A1),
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
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Local: $localSelecionado',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                color: const Color(0xFF0369A1),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (horarioSelecionado != null &&
                                      horarioSelecionado!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.access_time,
                                            size: 12,
                                            color: Color(0xFF0369A1),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Horário: $horarioSelecionado',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                color: const Color(0xFF0369A1),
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
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Obs: ${observacaoController.text}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              color: const Color(0xFF0369A1),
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
                        ],

                        // Espaçamento final antes dos botões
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
                                    // Para restaurante, envia strings vazias em local e horário
                                    String localFinal = '';
                                    String horarioFinal = '';
                                    if (mostrarLocal) {
                                      localFinal = localSelecionado ?? '';
                                      horarioFinal = horarioSelecionado ?? '';
                                    }
                                    _salvarDadosConsumo(
                                      codProduto,
                                      localFinal,
                                      observacaoController.text,
                                      dataPedido,
                                      horarioFinal,
                                    );
                                    Navigator.pop(context);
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
        );
      },
    );
  }

  void _salvarDadosConsumo(
    int codProduto,
    String local,
    String observacao,
    DateTime dataPedido,
    String horario,
  ) {
    context.read<CarrinhoProvider>().salvarDadosConsumo(
      codProduto,
      local,
      observacao,
      dataPedido,
      horario,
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
    final usuarioLogin =
        authProvider.usuario; // nome de usuário (ex: 'matheus')
    print(
      '🔵 [FuncionarioConsumo] codCliente: $codCliente, usuarioLogin: $usuarioLogin',
    );

    if (codCliente == null || usuarioLogin == null) {
      print('🔴 [FuncionarioConsumo] Erro: codCliente ou usuarioLogin nulo');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cliente não identificado'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // --- Buscar o cod_usuario e cod_encarregado do usuário logado (cliente) ---
    int? codUsuarioReal;
    int? codEncarregado;
    try {
      final sqlUsuario = '''
      SELECT cod_usuario, cod_encarregado FROM usuarios
      WHERE cod_cliente = \$1 AND usuario = \$2 AND is_encarregado = true
    ''';
      final result = await PostgresService().executeQuery(sqlUsuario, [
        codCliente,
        usuarioLogin,
      ]);
      if (result.isNotEmpty) {
        codUsuarioReal = result.first['cod_usuario'] as int;
        codEncarregado = result.first['cod_encarregado'] as int?;
        print(
          '🟢 [FuncionarioConsumo] cod_usuario: $codUsuarioReal, cod_encarregado: $codEncarregado',
        );
      } else {
        print(
          '⚠️ [FuncionarioConsumo] Usuário "$usuarioLogin" não é encarregado ou não existe para cliente $codCliente',
        );
      }
    } catch (e) {
      print('🔴 [FuncionarioConsumo] Erro ao buscar dados do usuário: $e');
    }

    // --- Se não encontrou cod_encarregado, lista vazia (ou pode mostrar todos? Vamos deixar vazio) ---
    if (codEncarregado == null) {
      print(
        '⚠️ [FuncionarioConsumo] Usuário não é encarregado, não exibirá funcionários.',
      );
      // Mostrar modal com lista vazia ou mensagem? Por enquanto, só retorna sem abrir.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Usuário não é encarregado. Sem funcionários associados.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // --- Buscar a equipe para obter os cod_usuarios permitidos ---
    List<int> codUsuariosPermitidos = [];
    try {
      final sqlEquipe = '''
      SELECT cod_usuarios FROM equipe
      WHERE cod_cliente = \$1 AND cod_encarregado = \$2
      LIMIT 1
    ''';
      final equipeResult = await PostgresService().executeQuery(sqlEquipe, [
        codCliente,
        codEncarregado,
      ]);
      if (equipeResult.isNotEmpty) {
        final dynamic usuariosArray = equipeResult.first['cod_usuarios'];
        if (usuariosArray is List) {
          codUsuariosPermitidos = usuariosArray.cast<int>();
          print(
            '🟢 [FuncionarioConsumo] Usuários permitidos pela equipe: $codUsuariosPermitidos',
          );
        } else {
          print(
            '⚠️ [FuncionarioConsumo] Formato inesperado do array: $usuariosArray',
          );
        }
      } else {
        print(
          '⚠️ [FuncionarioConsumo] Nenhuma equipe encontrada para encarregado $codEncarregado',
        );
      }
    } catch (e) {
      print('🔴 [FuncionarioConsumo] Erro ao buscar equipe: $e');
    }

    // Se não houver equipe ou lista de permitidos vazia, não exibe nenhum funcionário
    if (codUsuariosPermitidos.isEmpty) {
      print('⚠️ [FuncionarioConsumo] Sem equipe ou membros, lista vazia.');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum funcionário associado à sua equipe.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // --- CALCULA TIPO E ISCAMPO ---
    final int tipo = produto['campo_ou_restaurante'] ?? 0;
    final bool isCampo = (tipo == 0);

    List<Map<String, dynamic>> funcionarios = [];
    List<int> selecionadosCampo = [];
    List<int> selecionadosRestaurante = [];
    bool selecionarTodosCampo = false;
    bool selecionarTodosRestaurante = false;

    try {
      print('🔵 [FuncionarioConsumo] Executando query...');
      String sql = '''
      SELECT 
        cod_usuario AS cod_funcionario, 
        nome,
        cpf
      FROM usuarios 
      WHERE cod_cliente = \$1 
        AND consumidor = 'S'
        AND cod_usuario = ANY(\$2)
    ''';
      final params = <dynamic>[codCliente, codUsuariosPermitidos];

      if (!isCampo) {
        sql += " AND foto IS NOT NULL AND foto <> '' ";
      }
      sql += ' ORDER BY nome';

      funcionarios = await PostgresService().executeQuery(sql, params);
      print(
        '🟢 [FuncionarioConsumo] Funcionários carregados: ${funcionarios.length}',
      );
    } catch (e) {
      print('🔴 [FuncionarioConsumo] Erro ao carregar funcionários: $e');
      funcionarios = [];
    }

    // Se a lista de funcionários estiver vazia, mostrar aviso
    if (funcionarios.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nenhum funcionário consumidor encontrado nesta equipe.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final int codProduto = produto['cod_produto'];
    final Color corPrincipal = isCampo ? Colors.orange : Colors.green;
    final String tituloLista = isCampo
        ? 'Funcionários Campo'
        : 'Funcionários Restaurante';

    // Carrega seleções salvas
    final dados = dadosConsumoPorProduto[codProduto];
    if (dados != null) {
      selecionadosCampo = List<int>.from(dados['funcionarios_campo_ids'] ?? []);
      selecionadosRestaurante = List<int>.from(
        dados['funcionarios_restaurante_ids'] ?? [],
      );
    } else {
      selecionadosCampo = [];
      selecionadosRestaurante = [];
    }

    // Define a lista ativa com base no tipo
    List<int> selecionadosAtivos = isCampo
        ? List.from(selecionadosCampo)
        : List.from(selecionadosRestaurante);
    bool selecionarTodosAtivos = isCampo
        ? selecionarTodosCampo
        : selecionarTodosRestaurante;

    try {
      await showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            // Atualiza flag de "selecionar todos"
            selecionarTodosAtivos =
                funcionarios.isNotEmpty &&
                selecionadosAtivos.length == funcionarios.length;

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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Cabeçalho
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
                      // Info do produto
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
                      // Título da lista única
                      Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          color: corPrincipal.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isCampo ? Icons.agriculture : Icons.restaurant,
                              color: corPrincipal,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              tituloLista,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: corPrincipal,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Lista de funcionários
                      Expanded(
                        child: _buildFuncionariosList(
                          funcionarios,
                          selecionadosAtivos,
                          selecionarTodosAtivos,
                          corPrincipal,
                          (int funcionarioId, bool isSelected) {
                            setState(() {
                              if (isSelected) {
                                if (!selecionadosAtivos.contains(
                                  funcionarioId,
                                )) {
                                  selecionadosAtivos.add(funcionarioId);
                                }
                                // Exclusividade entre listas
                                if (isCampo) {
                                  selecionadosRestaurante.remove(funcionarioId);
                                } else {
                                  selecionadosCampo.remove(funcionarioId);
                                }
                              } else {
                                selecionadosAtivos.remove(funcionarioId);
                              }
                              // Sincroniza as listas de origem
                              if (isCampo) {
                                selecionadosCampo = List.from(
                                  selecionadosAtivos,
                                );
                              } else {
                                selecionadosRestaurante = List.from(
                                  selecionadosAtivos,
                                );
                              }
                              selecionarTodosAtivos =
                                  funcionarios.isNotEmpty &&
                                  selecionadosAtivos.length ==
                                      funcionarios.length;
                              if (isCampo) {
                                selecionarTodosCampo = selecionarTodosAtivos;
                                selecionarTodosRestaurante = false;
                              } else {
                                selecionarTodosRestaurante =
                                    selecionarTodosAtivos;
                                selecionarTodosCampo = false;
                              }
                            });
                          },
                          () {
                            setState(() {
                              if (selecionadosAtivos.length ==
                                  funcionarios.length) {
                                selecionadosAtivos.clear();
                              } else {
                                selecionadosAtivos = funcionarios
                                    .map((f) => f['cod_funcionario'] as int)
                                    .toList();
                                if (isCampo) {
                                  selecionadosRestaurante.clear();
                                } else {
                                  selecionadosCampo.clear();
                                }
                              }
                              if (isCampo) {
                                selecionadosCampo = List.from(
                                  selecionadosAtivos,
                                );
                                selecionarTodosCampo =
                                    selecionadosAtivos.length ==
                                    funcionarios.length;
                                selecionarTodosRestaurante = false;
                              } else {
                                selecionadosRestaurante = List.from(
                                  selecionadosAtivos,
                                );
                                selecionarTodosRestaurante =
                                    selecionadosAtivos.length ==
                                    funcionarios.length;
                                selecionarTodosCampo = false;
                              }
                              selecionarTodosAtivos =
                                  selecionadosAtivos.length ==
                                  funcionarios.length;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Resumo da seleção
                      if (selecionadosAtivos.isNotEmpty)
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
                                      'Resumo da seleção:',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${isCampo ? 'Campo' : 'Restaurante'}: ${selecionadosAtivos.length} funcionário(s)',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: corPrincipal.withOpacity(0.8),
                                ),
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
                                onPressed: () async {
                                  print(
                                    '🟢 [FuncionarioConsumo] Botão Salvar pressionado',
                                  );

                                  final totalFuncionarios =
                                      selecionadosAtivos.length;
                                  final int quantidadeAtual = context
                                      .read<CarrinhoProvider>()
                                      .quantidadeItem(codProduto);

                                  if (isCampo) {
                                    if (totalFuncionarios > quantidadeAtual) {
                                      await showDialog(
                                        context: context,
                                        builder: (_) => AlertDialog(
                                          title: const Row(
                                            children: [
                                              Icon(
                                                Icons.error,
                                                color: Colors.red,
                                                size: 28,
                                              ),
                                              SizedBox(width: 8),
                                              Text('Seleção Inválida'),
                                            ],
                                          ),
                                          content: Text(
                                            'Você selecionou $totalFuncionarios funcionário(s), mas a quantidade do produto é apenas $quantidadeAtual.\n\n'
                                            'Não é possível salvar essa seleção. Reduza o número de funcionários.',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              style: TextButton.styleFrom(
                                                backgroundColor: const Color(
                                                  0xFFDC3B40,
                                                ),
                                                foregroundColor: Colors.white,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 20,
                                                      vertical: 10,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                              ),
                                              child: const Text('OK'),
                                            ),
                                          ],
                                        ),
                                      );
                                      return;
                                    }

                                    if (quantidadeAtual > totalFuncionarios) {
                                      final justificativa =
                                          await _dialogoJustificativaExcesso(
                                            context,
                                            quantidadeAtual,
                                            totalFuncionarios,
                                          );
                                      if (justificativa == null ||
                                          justificativa.trim().isEmpty)
                                        return;
                                      context
                                          .read<CarrinhoProvider>()
                                          .salvarJustificativaExcesso(
                                            codProduto,
                                            justificativa,
                                          );
                                    }
                                  } else {
                                    if (totalFuncionarios != quantidadeAtual) {
                                      await showDialog(
                                        context: context,
                                        builder: (_) => AlertDialog(
                                          title: const Row(
                                            children: [
                                              Icon(
                                                Icons.error,
                                                color: Colors.red,
                                                size: 28,
                                              ),
                                              SizedBox(width: 8),
                                              Text('Quantidade Incompatível'),
                                            ],
                                          ),
                                          content: Text(
                                            'Para produtos de Restaurante, a quantidade de funcionários selecionados deve ser exatamente igual à quantidade do produto.\n\n'
                                            'Quantidade do produto: $quantidadeAtual\n'
                                            'Funcionários selecionados: $totalFuncionarios\n\n'
                                            'Ajuste a seleção para prosseguir.',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              style: TextButton.styleFrom(
                                                backgroundColor: const Color(
                                                  0xFFDC3B40,
                                                ),
                                                foregroundColor: Colors.white,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 20,
                                                      vertical: 10,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                              ),
                                              child: const Text('OK'),
                                            ),
                                          ],
                                        ),
                                      );
                                      return;
                                    }
                                  }

                                  // Prepara nomes e salva
                                  final nomes = selecionadosAtivos.map((id) {
                                    final funcionario = funcionarios.firstWhere(
                                      (f) => f['cod_funcionario'] == id,
                                    );
                                    final cpf =
                                        funcionario['cpf']?.toString() ?? '';
                                    final nome = funcionario['nome'] as String;
                                    return cpf.isNotEmpty
                                        ? '$nome - $cpf'
                                        : nome;
                                  }).toList();

                                  if (isCampo) {
                                    context
                                        .read<CarrinhoProvider>()
                                        .atualizarFuncionariosCampo(
                                          codProduto,
                                          selecionadosAtivos,
                                          nomes,
                                        );
                                    context
                                        .read<CarrinhoProvider>()
                                        .atualizarFuncionariosRestaurante(
                                          codProduto,
                                          [],
                                          [],
                                        );
                                  } else {
                                    context
                                        .read<CarrinhoProvider>()
                                        .atualizarFuncionariosRestaurante(
                                          codProduto,
                                          selecionadosAtivos,
                                          nomes,
                                        );
                                    context
                                        .read<CarrinhoProvider>()
                                        .atualizarFuncionariosCampo(
                                          codProduto,
                                          [],
                                          [],
                                        );
                                  }

                                  _salvarFuncionariosConsumo(
                                    codProduto: codProduto,
                                    idsCampo: isCampo ? selecionadosAtivos : [],
                                    nomesCampo: isCampo ? nomes : [],
                                    idsRestaurante: !isCampo
                                        ? selecionadosAtivos
                                        : [],
                                    nomesRestaurante: !isCampo ? nomes : [],
                                  );

                                  print(
                                    '🟢 [FuncionarioConsumo] Atualizado: ${isCampo ? "Campo" : "Restaurante"} ${nomes.length} funcionários',
                                  );
                                  Navigator.pop(context);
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
            );
          },
        ),
      );
    } catch (e) {
      print('🔴 [FuncionarioConsumo] Erro ao mostrar diálogo: $e');
    }
  }

  Widget _buildFuncionariosList(
    List<Map<String, dynamic>> funcionarios,
    List<int> selecionados,
    bool selecionarTodos,
    Color corPrincipal,
    Function(int, bool) onToggleItem,
    VoidCallback onToggleSelectAll,
  ) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // SELETOR TODOS (inalterado)
          if (funcionarios.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: corPrincipal.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: corPrincipal.withOpacity(0.5)),
              ),
              child: InkWell(
                onTap: onToggleSelectAll,
                borderRadius: BorderRadius.circular(10),
                child: Row(
                  children: [
                    Transform.scale(
                      scale: 1.0,
                      child: Checkbox(
                        value: selecionarTodos,
                        onChanged: (_) => onToggleSelectAll(),
                        activeColor: corPrincipal,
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
                          color: corPrincipal,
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
                        border: Border.all(color: corPrincipal),
                      ),
                      child: Text(
                        '${selecionados.length}/${funcionarios.length}',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: corPrincipal,
                        ),
                      ),
                    ),
                  ],
                ),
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
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: funcionarios.length,
              itemBuilder: (context, index) {
                final funcionario = funcionarios[index];
                final isSelected = selecionados.contains(
                  funcionario['cod_funcionario'],
                );
                final cpf = funcionario['cpf']?.toString() ?? '';
                final nome = funcionario['nome'] ?? 'Sem nome';
                final nomeExibicao = cpf.isNotEmpty ? '$nome - $cpf' : nome;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? corPrincipal.withOpacity(0.1)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? corPrincipal
                          : const Color(0xFFE2E8F0),
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onToggleItem(
                        funcionario['cod_funcionario'],
                        !isSelected,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? corPrincipal.withOpacity(0.2)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isSelected
                                      ? corPrincipal
                                      : const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  nome.isNotEmpty ? nome[0] : '?',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? corPrincipal
                                        : const Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                nomeExibicao,
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: isSelected
                                      ? corPrincipal
                                      : const Color(0xFF1E293B),
                                ),
                                overflow: TextOverflow.visible,
                                maxLines: 2,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Transform.scale(
                              scale: 1.1,
                              child: Checkbox(
                                value: isSelected,
                                onChanged: (_) => onToggleItem(
                                  funcionario['cod_funcionario'],
                                  !isSelected,
                                ),
                                activeColor: corPrincipal,
                                checkColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // Método auxiliar para o diálogo de justificativa
  Future<String?> _dialogoJustificativaExcesso(
    BuildContext context,
    int qtdProduto,
    int qtdFunc,
  ) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('⚠️ Excesso de quantidade'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Você tem $qtdProduto unidade(s) deste produto, mas selecionou apenas $qtdFunc funcionário(s).',
            ),
            const SizedBox(height: 12),
            const Text('Justifique o motivo do excesso (obrigatório):'),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText:
                    'Ex: Funcionários visitantes, reposição de estoque...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Salvar mesmo assim'),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogQuantidade(
    BuildContext context,
    Map<String, dynamic> produto,
    double preco, {
    int quantidadeAtual = 1, // 🔥 NOVO PARÂMETRO
  }) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final bool podeVerPreco = authProvider.podeVerPreco;

    // Formatação de moeda brasileira
    final NumberFormat realFormat = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    );

    int quantidade = quantidadeAtual; // 🔥 USA A QUANTIDADE ATUAL
    final TextEditingController qtdController = TextEditingController(
      text: quantidadeAtual.toString(),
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
                              realFormat.format(preco),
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
                                      realFormat.format(preco * quantidade),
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
                          const SizedBox(height: 36),
                        ],

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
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
                                    // 🔥 CHAMA O MÉTODO CORRETO
                                    _atualizarQuantidadeCarrinho(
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
                                        Icons.shopping_cart_checkout,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Atualizar',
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

  void _atualizarQuantidadeCarrinho(
    Map<String, dynamic> produto,
    int novaQuantidade,
    double preco,
  ) {
    final carrinho = context.read<CarrinhoProvider>();
    final int codProduto = produto['cod_produto'];

    // Remove o item atual
    carrinho.removerItem(codProduto);

    // Se a nova quantidade for maior que zero, adiciona usando o método já existente
    if (novaQuantidade > 0) {
      _adicionarAoCarrinho(produto, novaQuantidade, preco);
    }

    // Feedback visual
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          novaQuantidade > 0
              ? 'Quantidade atualizada para $novaQuantidade'
              : 'Item removido do carrinho',
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: novaQuantidade > 0 ? Colors.green : Colors.red,
      ),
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
