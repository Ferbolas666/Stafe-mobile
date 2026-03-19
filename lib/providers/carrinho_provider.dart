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
      // Novo item
      _itens.add({
        ...produto,
        'quantidade': quantidade,
        'preco': preco,
        'cod_grupo': codGrupo,
        'nome_grupo': nomeGrupo,
        'funcionarios': <int>[], // IDs dos funcionários selecionados
        'funcionarios_nomes': <String>[], // NOMES dos funcionários selecionados
        'local': null,
        'observacao': null,
        'data_pedido': null,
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

  // ============ FUNCIONÁRIOS (IDs e NOMES) ============

  /// Retorna a lista de IDs dos funcionários selecionados para um produto
  List<int> getFuncionariosSelecionados(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty ? List<int>.from(item['funcionarios'] ?? []) : [];
  }

  /// Retorna a lista de NOMES dos funcionários selecionados para um produto
  List<String> getFuncionariosNomesSelecionados(int codProduto) {
    final item = _itens.firstWhere(
      (i) => i['cod_produto'] == codProduto,
      orElse: () => {},
    );
    return item.isNotEmpty
        ? List<String>.from(item['funcionarios_nomes'] ?? [])
        : [];
  }

  /// Atualiza os funcionários (IDs e nomes) para um produto específico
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
      print('👥 Funcionários atualizados: $nomes');
    }
  }

  // ============ DADOS DE CONSUMO (local, observação, data) ============

  void salvarDadosConsumo(
    int codProduto,
    String local,
    String observacao,
    DateTime dataPedido,
  ) {
    final index = _itens.indexWhere((i) => i['cod_produto'] == codProduto);
    if (index != -1) {
      _itens[index]['local'] = local;
      _itens[index]['observacao'] = observacao;
      _itens[index]['data_pedido'] = dataPedido.toIso8601String();
      notifyListeners();
      print('📝 Dados de consumo salvos para produto $codProduto');
    }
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
        print('   Funcionários IDs: ${item['funcionarios']}');
        print('   Funcionários Nomes: ${item['funcionarios_nomes']}');
        print('   Local: ${item['local']}');
        print('   Observação: ${item['observacao']}');
        print('   Data pedido: ${item['data_pedido']}');
        print('   ---');
      }
    }
    print('==========================');
  }
}
