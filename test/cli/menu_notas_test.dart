import 'dart:io';

import 'package:caderno_fazenda/cli/interacao.dart';
import 'package:caderno_fazenda/cli/menu_caderno.dart';
import 'package:caderno_fazenda/cli/menu_notas.dart';
import 'package:caderno_fazenda/cli/terminal.dart';
import 'package:caderno_fazenda/notas/compras_repository.dart';
import 'package:caderno_fazenda/repositories/repositorios.dart';
import 'package:test/test.dart';

import '../ajuda/terminal_simulado.dart';

const _csv = 'test/notas/arquivos/planilha_exemplo.csv';
const _xml = 'test/notas/arquivos/nota_exemplo.xml';

Future<(String, ComprasRepositoryMemoria, int)> _rodar(
  List<String> respostas, {
  ComprasRepositoryMemoria? compras,
}) async {
  final repo = compras ?? ComprasRepositoryMemoria();
  final terminal = TerminalSimulado(respostas);
  try {
    await MenuNotas(
      Interacao(terminal),
      repo,
      agora: () => DateTime(2026, 12, 11),
    ).executar();
  } on EntradaEncerrada {
    // fim das respostas
  }
  return (terminal.saida, repo, terminal.respostasRestantes);
}

void main() {
  test('traz a planilha e mostra as consultas', () async {
    final (saida, repo, sobra) = await _rodar([
      '4', _csv, '', '', // trazer, sem repetidas, gravar
      '1', // consultas
      '1', '2', '3', '4', '5',
      '6', 'gasolina',
      '7', 'loja a',
      '8', '4432',
      '9',
      '10', '6', '03/2026',
      '1',
      '0', '0',
    ]);
    expect(sobra, 0);
    expect(await repo.listarTodos(), hasLength(6));
    expect(saida, contains('Linhas repetidas ......... 1'));
    expect(saida, contains('Total gasto ............ R\$ 25.342,15'));
    expect(saida, contains('fev/2026'));
    expect(saida, contains('Gasolina Comum: preço por L'));
    expect(saida, contains('o preço subiu'));
    expect(saida, contains('NF 4432 - Loja C'));
    expect(saida, contains('Período agora: Março de 2026.'));
    expect(saida, contains('Total gasto ............ R\$ 22.880,00'));
  });

  test(
    'importa o XML, deixa revisar e avisa quando a nota já existe',
    () async {
      final (saida, repo, sobra) = await _rodar([
        '2', _xml, '1', 'Herbicida Teste 20L', '', '', '', '',
        '2', _xml, '', '', // segunda vez: padrão é NÃO gravar
        '0',
      ]);
      expect(sobra, 0);
      final itens = await repo.listarTodos();
      expect(itens, hasLength(3));
      expect(itens.first.produto, 'Herbicida Teste 20L');
      expect(itens.first.quantidade, 60);
      expect(saida, contains('frete'));
      expect(saida, contains('JÁ ESTÁ nas compras'));
      expect(saida, contains('NF 1234 não foi gravada'));
    },
  );

  test('lança à mão, confere e corrige', () async {
    final (saida, repo, sobra) = await _rodar([
      '3',
      'Sal mineral',
      '',
      '25',
      '3',
      '',
      '',
      'Casa do Campo',
      '',
      '1.234,56',
      '',
      '6',
      '',
      '7',
      'sal',
      '1',
      '',
      'Sal mineral 25 kg',
      '',
      '',
      '',
      '',
      '',
      '',
      '',
      '',
      '',
      '',
      '0',
    ]);
    expect(sobra, 0);
    final item = (await repo.listarTodos()).single;
    expect(item.produto, 'Sal mineral 25 kg');
    expect(item.valorTotal, 1234.56);
    expect(item.unidade, 'Kg');
    expect(item.origem, 'Lançamento manual');
    expect(saida, contains('Sem espécie ou descrição'));
    expect(saida, contains('Compra corrigida.'));
  });

  test('pelo Caderno: liga as compras de insumo ao cadastro', () async {
    final repos = Repositorios.memoria();
    final terminal = TerminalSimulado([
      '12', // Notas fiscais e compras
      '4',
      _csv,
      '',
      '',
      '8',
      's',
      '8',
      '0',
      '0',
    ]);
    await MenuCaderno(
      repos,
      terminal,
      agora: () => DateTime(2026, 12, 11),
      compras: ComprasRepositoryMemoria(),
    ).executar();
    final insumos = await repos.insumos.listarTodos();
    expect(insumos.single.nome, 'Herbicida X');
    expect(insumos.single.tipo, 'Herbicida');
    expect(
      terminal.saida,
      contains('Todos os insumos comprados estão no cadastro.'),
    );
  });

  test('salva o CSV para a planilha', () async {
    final pasta = Directory.systemTemp.createTempSync('notas_');
    addTearDown(() => pasta.deleteSync(recursive: true));
    final destino = '${pasta.path}/saida.csv';
    final (_, _, sobra) = await _rodar(['4', _csv, '', '', '5', destino, '0']);
    expect(sobra, 0);
    expect(File(destino).readAsStringSync(), startsWith('Produto,Data,'));
  });
}
