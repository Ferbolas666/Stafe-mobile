import 'package:flutter/material.dart';

class CarrinhoProvider extends ChangeNotifier {
  // Lista de itens no carrinho
  final List<Map<String, dynamic>> _itens = [];

  // ============ GETTERS ============

  // Lista completa de itens
  List<Map<String, dynamic>> get itens => List.from(_itens);

  // Quantidade total de unidades (soma de todas as quantidades)
  int get quantidadeTotalItens {
    int total = 0;
    for (var item in _itens) {
      total += (item['quantidade'] as int?) ?? 1;
    }
    return total;
  }

  // Quantidade de produtos diferentes
  int get quantidadeProdutosDiferentes => _itens.length;

  // Valor total do carrinho
  double get total {
    double total = 0.0;
    for (var item in _itens) {
      final preco = double.tryParse(item['preco']?.toString() ?? '0') ?? 0;
      final quantidade = item['quantidade'] ?? 1;
      total += preco * quantidade;
    }
    return total;
  }

  // ============ MÉTODOS PRINCIPAIS ============

  // Adicionar ou atualizar item no carrinho
  void adicionarItem({
    required Map<String, dynamic> produto,
    required int quantidade,
    required double preco,
    required int codGrupo,
    required String nomeGrupo,
  }) {
    final int codProduto = produto['cod_produto'];
    final int index = _itens.indexWhere(
      (item) => item['cod_produto'] == codProduto,
    );

    if (index != -1) {
      // Já existe → atualiza quantidade
      _itens[index]['quantidade'] =
          (_itens[index]['quantidade'] ?? 1) + quantidade;
    } else {
      // Novo item – inclui todos os campos necessários
      _itens.add({
        ...produto,
        'quantidade': quantidade,
        'preco': preco,
        'cod_grupo': codGrupo,
        'nome_grupo': nomeGrupo,
        // Campos originais (unificados)
        'funcionarios': <int>[],
        'funcionarios_nomes': <String>[],
        // Novos campos separados para Campo e Restaurante
        'funcionarios_campo': <int>[],
        'funcionarios_campo_nomes': <String>[],
        'funcionarios_restaurante': <int>[],
        'funcionarios_restaurante_nomes': <String>[],
        // Dados de consumo
        'local': null,
        'observacao': null,
        'data_pedido': null,
        'horario_consumo': null,
        'adicionado_em': DateTime.now().toIso8601String(),
      });
    }

    notifyListeners();

    // Debug
    print('🛒 Item adicionado: ${produto['descricao']} x$quantidade');
    _imprimirResumo();
  }

  // Atualizar quantidade específica de um produto
  void atualizarQuantidade(int codProduto, int novaQuantidade) {
    final int index = _itens.indexWhere(
      (item) => item['cod_produto'] == codProduto,
    );

    if (index != -1) {
      if (novaQuantidade > 0) {
        _itens[index]['quantidade'] = novaQuantidade;
      } else {
        // Se quantidade for 0 ou negativa, REMOVE o item
        _itens.removeAt(index);
      }
      notifyListeners();
      print('🛒 Quantidade atualizada para $novaQuantidade');
    }
  }

  // Remover um item específico
  void removerItem(int codProduto) {
    _itens.removeWhere((item) => item['cod_produto'] == codProduto);
    notifyListeners();
    print('🛒 Item removido');
    _imprimirResumo();
  }

  // Limpar TODO o carrinho (após finalizar venda)
  void limparCarrinho() {
    _itens.clear();
    notifyListeners();
    print('🛒 CARRINHO LIMPO!');
  }

  // ============ MÉTODOS DE CONSULTA ============

  // Verificar se um produto já está no carrinho
  bool itemExisteNoCarrinho(int codProduto) {
    return _itens.any((item) => item['cod_produto'] == codProduto);
  }

  // Obter quantidade de um produto específico
  int quantidadeItem(int codProduto) {
    try {
      final item = _itens.firstWhere(
        (item) => item['cod_produto'] == codProduto,
      );
      return item['quantidade'] ?? 0;
    } catch (e) {
      return 0; // Se não encontrar, retorna 0
    }
  }

  // ============ FUNCIONÁRIOS (versão antiga, unificada) ============
  // Mantida para compatibilidade com outras partes do código

  List<int> getFuncionariosSelecionados(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty ? List<int>.from(item['funcionarios'] ?? []) : [];
  }

  List<String> getFuncionariosNomesSelecionados(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty
        ? List<String>.from(item['funcionarios_nomes'] ?? [])
        : [];
  }

  void atualizarFuncionarios(
    int codProduto,
    List<int> ids,
    List<String> nomes,
  ) {
    final index = _itens.indexWhere((i) => i['cod_produto'] == codProduto);
    if (index != -1) {
      _itens[index]['funcionarios'] = ids;
      _itens[index]['funcionarios_nomes'] = nomes;
      notifyListeners();
      print('👥 Funcionários atualizados (unificado): $nomes');
    }
  }

  // ============ FUNCIONÁRIOS CAMPO ============

  List<int> getFuncionariosCampo(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty
        ? List<int>.from(item['funcionarios_campo'] ?? [])
        : [];
  }

  List<String> getFuncionariosCampoNomes(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty
        ? List<String>.from(item['funcionarios_campo_nomes'] ?? [])
        : [];
  }

  void atualizarFuncionariosCampo(
    int codProduto,
    List<int> ids,
    List<String> nomes,
  ) {
    final index = _itens.indexWhere((i) => i['cod_produto'] == codProduto);
    if (index != -1) {
      _itens[index]['funcionarios_campo'] = ids;
      _itens[index]['funcionarios_campo_nomes'] = nomes;
      notifyListeners();
      print('👥 Funcionários CAMPO atualizados: $nomes');
    }
  }

  // ============ FUNCIONÁRIOS RESTAURANTE ============

  List<int> getFuncionariosRestaurante(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty
        ? List<int>.from(item['funcionarios_restaurante'] ?? [])
        : [];
  }

  List<String> getFuncionariosRestauranteNomes(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty
        ? List<String>.from(item['funcionarios_restaurante_nomes'] ?? [])
        : [];
  }

  void atualizarFuncionariosRestaurante(
    int codProduto,
    List<int> ids,
    List<String> nomes,
  ) {
    final index = _itens.indexWhere((i) => i['cod_produto'] == codProduto);
    if (index != -1) {
      _itens[index]['funcionarios_restaurante'] = ids;
      _itens[index]['funcionarios_restaurante_nomes'] = nomes;
      notifyListeners();
      print('👥 Funcionários RESTAURANTE atualizados: $nomes');
    }
  }

  // ============ DADOS DE CONSUMO (local, observação, data) ============

  void salvarDadosConsumo(
    int codProduto,
    String local,
    String observacao,
    DateTime dataPedido,
    String horario,
  ) {
    final index = _itens.indexWhere((i) => i['cod_produto'] == codProduto);
    if (index != -1) {
      _itens[index]['local'] = local;
      _itens[index]['observacao'] = observacao;
      _itens[index]['data_pedido'] = dataPedido.toIso8601String();
      _itens[index]['horario_consumo'] = horario;
      notifyListeners();
      print(
        '📝 Dados de consumo salvos para produto $codProduto (horário: $horario)',
      );
    }
  }

  // ============ JUSTIFICATIVA DE EXCESSO ============

  void salvarJustificativaExcesso(int codProduto, String justificativa) {
    final index = _itens.indexWhere((i) => i['cod_produto'] == codProduto);
    if (index != -1) {
      _itens[index]['justificativa_excesso'] = justificativa;
      notifyListeners();
    }
  }

  // 🔥 Getter para recuperar a justificativa (usado na finalização)
  String getJustificativaExcesso(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty
        ? (item['justificativa_excesso']?.toString() ?? '')
        : '';
  }

  // ============ MÉTODOS DE DEBUG ============

  void _imprimirResumo() {
    print('=== RESUMO CARRINHO ===');
    print('Produtos diferentes: ${_itens.length}');
    print('Unidades totais: $quantidadeTotalItens');
    print('Valor total: R\$${total.toStringAsFixed(2)}');
    print('=======================');
  }

  void imprimirCarrinhoCompleto() {
    print('=== CARRINHO COMPLETO ===');
    if (_itens.isEmpty) {
      print('Carrinho vazio');
    } else {
      for (var i = 0; i < _itens.length; i++) {
        final item = _itens[i];
        print('${i + 1}. ${item['descricao']}');
        print('   Grupo: ${item['nome_grupo']}');
        print('   Qtd: ${item['quantidade']} x R\$${item['preco']}');
        print(
          '   Subtotal: R\$${(item['preco'] * item['quantidade']).toStringAsFixed(2)}',
        );
        print('   Funcionários IDs (unificado): ${item['funcionarios']}');
        print(
          '   Funcionários Nomes (unificado): ${item['funcionarios_nomes']}',
        );
        print('   Funcionários CAMPO IDs: ${item['funcionarios_campo']}');
        print(
          '   Funcionários CAMPO Nomes: ${item['funcionarios_campo_nomes']}',
        );
        print(
          '   Funcionários RESTAURANTE IDs: ${item['funcionarios_restaurante']}',
        );
        print(
          '   Funcionários RESTAURANTE Nomes: ${item['funcionarios_restaurante_nomes']}',
        );
        print('   Local: ${item['local']}');
        print('   Observação: ${item['observacao']}');
        print('   Data pedido: ${item['data_pedido']}');
        print('   ---');
      }
    }
    print('==========================');
  }
}
