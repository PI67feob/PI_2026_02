import 'package:caderno_fazenda/cli/interacao.dart';
import 'package:caderno_fazenda/cli/menu_caderno.dart';
import 'package:caderno_fazenda/cli/menu_folha.dart';
import 'package:caderno_fazenda/cli/terminal.dart';
import 'package:caderno_fazenda/folha/folha_repository.dart';
import 'package:caderno_fazenda/repositories/repositorios.dart';
import 'package:test/test.dart';

import '../ajuda/terminal_simulado.dart';

// Pessoas e valores inventados (ver test/folha/arquivos/aba_exemplo.csv).
const _csv = 'test/folha/arquivos/aba_exemplo.csv';

Future<(String, FolhaRepositoryMemoria, int)> _rodar(
  List<String> respostas, {
  FolhaRepositoryMemoria? repo,
}) async {
  final folha = repo ?? FolhaRepositoryMemoria();
  final terminal = TerminalSimulado(respostas);
  try {
    await MenuFolha(
      Interacao(terminal),
      folha,
      agora: () => DateTime(2026, 12, 11),
      avisoOrigem: 'A folha fica em teste.',
    ).executar();
  } on EntradaEncerrada {
    // fim das respostas
  }
  return (terminal.saida, folha, terminal.respostasRestantes);
}

void main() {
  test('traz a folha e mostra as consultas', () async {
    final (saida, repo, sobra) = await _rodar([
      '1', // folha vazia
      '8', _csv, '', // trazer e gravar
      '1', '', // resumo do mês (último: nov/2026)
      '2', '10/2026', // a pagar em outubro
      '3', '13/2026', '05/2026', '11/2026', // adiantamentos (erra o mês)
      '4', '', // ano mês a mês
      '5', '', // ano por funcionário
      '6', 'silva', '', // histórico
      '6', 'a', '3', '', // histórico, escolhe na lista
      '6', 'ninguem',
      '7', '', // ocorrências
      '9', // conferir
      '0',
    ]);
    expect(sobra, 0);
    expect((await repo.carregar()).lancamentos, hasLength(5));
    expect(saida, contains('Ainda está vazio'));
    expect(saida, contains('A folha está vazia'));
    expect(saida, contains('A folha fica em teste.'));
    expect(saida, contains('Atenção: tem salário dos funcionários.'));
    expect(saida, contains('Lançamentos ......... 5'));
    expect(saida, contains('Meses na folha: de out./2026 até nov./2026.'));
    expect(saida, contains('A PAGAR NO FECHAMENTO .......... R\$ 4.850,00'));
    expect(saida, contains('05/12/2026 (5º dia útil)'));
    expect(saida, contains('Vencimento INSS e FGTS ......... 18/12/2026'));
    expect(saida, contains('Custo total do mês ............. R\$ 6.260,00'));
    expect(saida, contains('Total do mês: R\$ 2.250,00'));
    expect(saida, contains('Não entendi o mês'));
    expect(saida, contains('mai./2026 não está na folha'));
    expect(saida, contains('Total: R\$ 2.300,00'));
    expect(saida, contains('R\$ 10.800,00'));
    expect(saida, contains('Beltrano Silva, 2026'));
    expect(saida, contains('Total recebido em 2026: R\$ 7.500,00'));
    expect(saida, contains('nov./2026: DEMITIDO'));
    expect(saida, contains('Fulano de Tal, 2026'));
    expect(saida, contains('Ninguém na folha com "ninguem"'));
    expect(saida, contains('out./2026  Ciclana Souza: Doença'));
    expect(saida, contains('Nada de errado em 5 lançamentos.'));
  });

  test('arquivo que não é da folha', () async {
    final (saida, _, _) = await _rodar([
      '8',
      'test/despesas/arquivos/pagamentos.csv',
      '0',
    ]);
    expect(saida, contains('Não achei a tabela "6. Lançamentos'));
  });

  test('o menu principal abre a folha', () async {
    final terminal = TerminalSimulado(['14', '0', '0']);
    await MenuCaderno(
      Repositorios.memoria(),
      terminal,
      folha: FolhaRepositoryMemoria(),
      avisoFolha: 'aviso da folha',
    ).executar();
    expect(terminal.saida, contains('FOLHA DE PAGAMENTO'));
    expect(terminal.saida, contains('aviso da folha'));
  });
}
