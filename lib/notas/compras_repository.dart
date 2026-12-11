import 'dart:io';

import 'package:caderno_fazenda/exceptions/persistencia_exception.dart';
import 'package:caderno_fazenda/notas/item_nota.dart';
import 'package:caderno_fazenda/notas/planilha_csv.dart';

/// Arquivo onde as compras ficam quando o programa roda sem banco.
const String arquivoPadraoDeCompras = 'dados/notas_fiscais.csv';

/// Onde ficam guardadas as compras (as linhas da planilha de notas).
///
/// Três formas, trocáveis sem mexer no menu nem nas consultas:
/// - [ComprasRepositoryMemoria]: testes e demonstração;
/// - [ComprasRepositoryArquivo]: um CSV no próprio computador, no mesmo
///   formato da planilha (padrão do programa, funciona sem internet);
/// - `ComprasRepositoryMysql`: a tabela `nota_fiscal_item` no MySQL da AWS.
abstract interface class ComprasRepository {
  /// De onde vêm os dados, para mostrar na tela.
  String get origem;

  Future<List<ItemNota>> listarTodos();

  /// Grava várias linhas novas de uma vez e devolve as linhas com id.
  Future<List<ItemNota>> adicionar(List<ItemNota> itens);

  /// Troca uma linha já gravada (pelo id) pela versão corrigida.
  Future<void> atualizar(ItemNota item);

  Future<bool> remover(int id);

  /// Apaga tudo e grava [itens] no lugar (usado ao trazer a planilha inteira).
  Future<void> substituirTudo(List<ItemNota> itens);
}

/// Compras em memória: somem quando o programa fecha.
class ComprasRepositoryMemoria implements ComprasRepository {
  final List<ItemNota> _itens = [];
  int _proximoId = 1;

  @override
  String get origem => 'memória (some ao fechar)';

  @override
  Future<List<ItemNota>> listarTodos() async => List.of(_itens);

  @override
  Future<List<ItemNota>> adicionar(List<ItemNota> itens) async {
    final gravados = [
      for (final item in itens)
        item.copiar(semId: true)..definirId(_proximoId++),
    ];
    _itens.addAll(gravados);
    return gravados;
  }

  @override
  Future<void> atualizar(ItemNota item) async {
    final i = _itens.indexWhere((x) => x.id == item.id);
    if (i < 0) {
      throw PersistenciaException(
        'atualizar compra',
        causa: 'id ${item.id} não existe',
      );
    }
    _itens[i] = item;
  }

  @override
  Future<bool> remover(int id) async {
    final antes = _itens.length;
    _itens.removeWhere((x) => x.id == id);
    return _itens.length < antes;
  }

  @override
  Future<void> substituirTudo(List<ItemNota> itens) async {
    _itens.clear();
    _proximoId = 1;
    await adicionar(itens);
  }
}

/// Compras num arquivo CSV no formato da planilha.
///
/// O arquivo pode ser aberto no Excel ou importado no Google Sheets a
/// qualquer momento. Cada gravação reescreve o arquivo inteiro passando por um
/// arquivo temporário, para uma queda de luz no meio não corromper os dados.
/// Os ids valem só enquanto o programa está aberto (são a posição da linha).
class ComprasRepositoryArquivo implements ComprasRepository {
  final File arquivo;
  final ComprasRepositoryMemoria _memoria = ComprasRepositoryMemoria();
  bool _carregado = false;

  ComprasRepositoryArquivo(String caminho) : arquivo = File(caminho);

  @override
  String get origem => 'arquivo ${arquivo.path}';

  Future<void> _carregar() async {
    if (_carregado) {
      return;
    }
    try {
      if (await arquivo.exists()) {
        final texto = await arquivo.readAsString();
        if (texto.trim().isNotEmpty) {
          await _memoria.substituirTudo(lerPlanilha(texto).itens);
        }
      }
    } on FormatException catch (erro) {
      throw PersistenciaException('ler ${arquivo.path}', causa: erro.message);
    } on FileSystemException catch (erro) {
      throw PersistenciaException('ler ${arquivo.path}', causa: erro.message);
    }
    _carregado = true;
  }

  Future<void> _gravar() async {
    try {
      await arquivo.parent.create(recursive: true);
      final temporario = File('${arquivo.path}.tmp');
      await temporario.writeAsString(
        escreverPlanilha(await _memoria.listarTodos()),
        flush: true,
      );
      await temporario.rename(arquivo.path);
    } on FileSystemException catch (erro) {
      throw PersistenciaException(
        'gravar ${arquivo.path}',
        causa: erro.message,
      );
    }
  }

  @override
  Future<List<ItemNota>> listarTodos() async {
    await _carregar();
    return _memoria.listarTodos();
  }

  @override
  Future<List<ItemNota>> adicionar(List<ItemNota> itens) async {
    await _carregar();
    final gravados = await _memoria.adicionar(itens);
    await _gravar();
    return gravados;
  }

  @override
  Future<void> atualizar(ItemNota item) async {
    await _carregar();
    await _memoria.atualizar(item);
    await _gravar();
  }

  @override
  Future<bool> remover(int id) async {
    await _carregar();
    final removeu = await _memoria.remover(id);
    if (removeu) {
      await _gravar();
    }
    return removeu;
  }

  @override
  Future<void> substituirTudo(List<ItemNota> itens) async {
    await _carregar();
    await _memoria.substituirTudo(itens);
    await _gravar();
  }
}
