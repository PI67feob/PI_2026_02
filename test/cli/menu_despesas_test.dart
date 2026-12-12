import 'dart:io';

import 'package:caderno_fazenda/cli/interacao.dart';
import 'package:caderno_fazenda/cli/menu_caderno.dart';
import 'package:caderno_fazenda/cli/menu_despesas.dart';
import 'package:caderno_fazenda/cli/terminal.dart';
import 'package:caderno_fazenda/despesas/despesas_repository.dart';
import 'package:caderno_fazenda/despesas/modelos_despesas.dart';
import 'package:caderno_fazenda/despesas/planilha_despesas_csv.dart';
import 'package:caderno_fazenda/repositories/repositorios.dart';
import 'package:test/test.dart';

import '../ajuda/terminal_simulado.dart';

const _pasta = 'test/despesas/arquivos';

DadosDespesas _exemplo() {
  LeituraDespesas ler(String nome) =>
      lerAbaDespesas(File('$_pasta/$nome').readAsStringSync());
  return DadosDespesas(
    contas: ler('cadastro_de_contas.csv').contas.toList(),
    contasDoMes: ler('contas_do_mes.csv').contasDoMes.toList(),
    pagamentos: ler('pagamentos.csv').pagamentos.toList(),
  );
}

Future<(String, DespesasRepositoryMemoria, int)> _rodar(
  List<String> respostas, {
  DadosDespesas? dados,
}) async {
  final repo = DespesasRepositoryMemoria(dados);
  final terminal = TerminalSimulado(respostas);
  try {
    await MenuDespesas(
      Interacao(terminal),
      repo,
      agora: () => DateTime(2026, 12, 11, 15, 30),
    ).executar();
  } on EntradaEncerrada {
    // fim das respostas
  }
  return (terminal.saida, repo, terminal.respostasRestantes);
}

void main() {
  test('traz as três abas e mostra as consultas', () async {
    final (saida, repo, sobra) = await _rodar([
      '9',
      '$_pasta/pagamentos.csv',
      '$_pasta/cadastro_de_contas.csv',
      '$_pasta/contas_do_mes.csv',
      '', // trocar
      '1', // cheques aguardando
      '3', '12/2026', // despesas do mês
      '4', // vencendo
      '5', '', // comparativo do ano atual
      '11', // conferir
      '0',
    ]);
    expect(sobra, 0);
    final dados = await repo.carregar();
    expect(dados.contas, hasLength(4));
    expect(dados.contasDoMes, hasLength(4));
    expect(dados.pagamentos, hasLength(5));
    expect(saida, contains('Ainda está vazio'));
    // Depois de trazer, o resumo do topo do menu se atualiza.
    expect(saida, contains('3 cheques aguardando desconto (R\$ 1.480,00).'));
    expect(saida, contains('Aba "Contas do mês": 4 linhas lidas'));
    expect(saida, contains('mês errado'));
    expect(saida, contains('Total aguardando: R\$ 1.480,00 em 3.'));
    expect(saida, contains('!!  100001'));
    expect(saida, contains('Dezembro de 2026'));
    expect(saida, contains('Falta pagar .......... R\$ 700,00'));
    expect(saida, contains('venceu há 1 dia'));
    expect(saida, contains('vence em 4 dias'));
    expect(saida, contains('Total do ano: R\$ 250,00'));
    expect(saida, contains('R\$ 1.480,00 em cheques que ainda não caíram'));
    expect(saida, contains('Cheque com número repetido (1):'));
  });

  test('dar baixa: escolhe entre cheques de mesmo número e aceita data sem '
      'ano', () async {
    final (saida, repo, sobra) = await _rodar([
      '2', '100003', // dois cheques com esse número
      '1', // o primeiro
      '', // valor igual
      '05/12', '', // sem ano: confirma 05/12/2026
      '0',
    ], dados: _exemplo());
    expect(sobra, 0);
    expect(saida, contains('Há 2 cheques com o nº 100003'));
    expect(saida, contains('Cheque nº 100003 descontado em 05/12/2026.'));
    final p = (await repo.carregar()).pagamentos.firstWhere(
      (p) => p.numeroCheque == '100003' && p.conta == 'Compras',
    );
    expect(p.dataDesconto, DateTime(2026, 12, 5));
  });

  test('dar baixa: valor diferente do extrato pergunta antes', () async {
    final (saida, repo, _) = await _rodar([
      '2', '100001', '999', 'n', // não dá baixa
      '0',
    ], dados: _exemplo());
    expect(saida, contains('não bate com o cheque'));
    final p = (await repo.carregar()).chequesNumero('100001').single;
    expect(p.dataDesconto, isNull);
  });

  test('lançar cheque com número repetido pergunta antes', () async {
    final (saida, repo, sobra) = await _rodar([
      '7', '2', '5', // Combustível, cheque
      '100002', 's', // número repetido, lançar mesmo assim
      '300', '', 'Posto exemplo', '', '', // valor, hoje, quem, mês, obs
      '0',
    ], dados: _exemplo());
    expect(sobra, 0);
    expect(saida, contains('Já existe cheque com o nº 100002'));
    final dados = await repo.carregar();
    expect(dados.chequesNumero('100002'), hasLength(2));
    final novo = dados.pagamentos.last;
    expect(novo.conta, 'Combustível');
    expect(novo.data, DateTime(2026, 12, 11));
    expect(novo.mesDaConta, const Competencia(2026, 12));
    expect(novo.quemRecebeu, 'Posto exemplo');
  });

  test('pagamento sem conta do mês cria a conta (regra do chat)', () async {
    final (saida, repo, sobra) = await _rodar([
      '7', '3', '4', // Compras, pix
      '120', '15/01/2027', '', '', // valor, data, mês (jan/2027), obs
      '', // criar conta do mês
      '0',
    ], dados: _exemplo());
    expect(sobra, 0);
    final dados = await repo.carregar();
    final conta = dados.contaDoMes('Compras', const Competencia(2027, 1))!;
    expect(conta.valor, 120);
    expect(conta.vencimento, DateTime(2027, 1, 15));
    expect(saida, contains('Lançado: Pix'));
  });

  test('pagamento acima da conta oferece aumentar o valor', () async {
    final (_, repo, sobra) = await _rodar([
      '7', '1', '4', // Aluguel, pix
      '450', '', '', '', // valor, hoje, mês dez/2026, obs
      '', // aumentar a conta para 450
      '0',
    ], dados: _exemplo());
    expect(sobra, 0);
    final conta = (await repo.carregar()).contaDoMes(
      'Aluguel',
      const Competencia(2026, 12),
    )!;
    expect(conta.valor, 450);
  });

  test('lançar conta que já existe soma o valor', () async {
    final (saida, repo, sobra) = await _rodar([
      '6',
      '1',
      '12/2026',
      '100',
      '6',
      '2',
      '01/2027',
      '250',
      '20/01/2027',
      'gasolina',
      '0',
    ], dados: _exemplo());
    expect(sobra, 0);
    expect(saida, contains('Aluguel | 2026-12 agora vale R\$ 500,00.'));
    final dados = await repo.carregar();
    final nova = dados.contaDoMes('Combustível', const Competencia(2027, 1))!;
    expect(nova.valor, 250);
    expect(nova.observacao, 'gasolina');
  });

  test('cadastro: nova conta e nome repetido', () async {
    final (saida, repo, sobra) = await _rodar([
      '8',
      's',
      'Energia',
      '1',
      '',
      '8',
      's',
      'aluguel',
      '0',
    ], dados: _exemplo());
    expect(sobra, 0);
    expect(saida, contains('Conta "Energia" cadastrada.'));
    expect(saida, contains('Já existe a conta "Aluguel".'));
    expect((await repo.carregar()).conta('energia')!.tipo, TipoConta.fixa);
  });

  test('salvar cópia escreve os três CSVs', () async {
    final pasta = await Directory.systemTemp.createTemp('copia_despesas_');
    addTearDown(() => pasta.delete(recursive: true));
    final (saida, _, sobra) = await _rodar([
      '10',
      pasta.path,
      '0',
    ], dados: _exemplo());
    expect(sobra, 0);
    expect(saida, contains('Três arquivos salvos'));
    final pagamentos = File('${pasta.path}/pagamentos.csv').readAsStringSync();
    expect(lerAbaDespesas(pagamentos).pagamentos, hasLength(5));
  });

  test('o menu principal abre Despesas e cheques', () async {
    final terminal = TerminalSimulado(['13', '0', '0']);
    await MenuCaderno(
      Repositorios.memoria(),
      terminal,
      despesas: DespesasRepositoryMemoria(_exemplo()),
      agora: () => DateTime(2026, 12, 11),
    ).executar();
    expect(terminal.saida, contains('DESPESAS E CHEQUES'));
    expect(terminal.saida, contains('3 cheques aguardando desconto'));
    expect(terminal.saida, contains('1 conta atrasada.'));
  });
}
