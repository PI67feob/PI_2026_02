import 'package:caderno_fazenda/despesas/despesas_repository.dart';
import 'package:caderno_fazenda/despesas/modelos_despesas.dart';
import 'package:caderno_fazenda/exceptions/persistencia_exception.dart';
import 'package:caderno_fazenda/notas/texto_simples.dart';
import 'package:caderno_fazenda/repositories/mysql/ajuda_mysql.dart';
import 'package:caderno_fazenda/repositories/mysql/conexao_mysql.dart';

/// Despesas nas tabelas `conta_despesa`, `conta_mes` e `pagamento_despesa`
/// do MySQL (script `banco/despesas.sql`).
///
/// [gravar] troca tudo dentro de uma transação: ou grava tudo, ou nada.
class DespesasRepositoryMysql implements DespesasRepository {
  final ConexaoMysql _banco;

  DespesasRepositoryMysql(this._banco);

  @override
  String get origem => 'MySQL na AWS (tabelas de despesas)';

  @override
  Future<DadosDespesas> carregar() {
    return _banco.usar('ler despesas', (conexao) async {
      final dados = DadosDespesas();
      final contas = await conexao.execute(
        'SELECT nome, tipo, em_uso, observacao FROM conta_despesa '
        'ORDER BY nome',
      );
      for (final linha in contas.rows) {
        final l = linha.assoc();
        dados.contas.add(
          ContaDespesa(
            nome: l['nome'].toString(),
            tipo: TipoConta.ler(l['tipo'].toString()) ?? TipoConta.variavel,
            emUso: l['em_uso'].toString() != '0',
            observacao: textoOuNulo(l['observacao']) ?? '',
          ),
        );
      }
      final meses = await conexao.execute(
        'SELECT c.nome, m.mes_referencia, m.valor, m.vencimento, '
        'm.observacao FROM conta_mes m '
        'JOIN conta_despesa c ON c.id_conta_despesa = m.id_conta_despesa '
        'ORDER BY m.mes_referencia, c.nome',
      );
      for (final linha in meses.rows) {
        final l = linha.assoc();
        dados.contasDoMes.add(
          ContaDoMes(
            conta: l['nome'].toString(),
            mes: Competencia.de(DateTime.parse(l['mes_referencia'].toString())),
            valor: decimal(l['valor']),
            vencimento: _data(l['vencimento']),
            observacao: textoOuNulo(l['observacao']) ?? '',
          ),
        );
      }
      final pagamentos = await conexao.execute(
        'SELECT c.nome, m.mes_referencia, p.forma, p.valor, p.data_pagamento, '
        'p.numero_cheque, p.quem_recebeu, p.data_desconto, p.observacao '
        'FROM pagamento_despesa p '
        'JOIN conta_mes m ON m.id_conta_mes = p.id_conta_mes '
        'JOIN conta_despesa c ON c.id_conta_despesa = m.id_conta_despesa '
        'ORDER BY p.data_pagamento, p.id_pagamento_despesa',
      );
      for (final linha in pagamentos.rows) {
        final l = linha.assoc();
        dados.pagamentos.add(
          Pagamento(
            conta: l['nome'].toString(),
            mesDaConta: Competencia.de(
              DateTime.parse(l['mes_referencia'].toString()),
            ),
            forma:
                FormaPagamento.ler(l['forma'].toString()) ?? FormaPagamento.pix,
            valor: decimal(l['valor']),
            data: _data(l['data_pagamento']),
            numeroCheque: textoOuNulo(l['numero_cheque']) ?? '',
            quemRecebeu: textoOuNulo(l['quem_recebeu']) ?? '',
            dataDesconto: _data(l['data_desconto']),
            observacao: textoOuNulo(l['observacao']) ?? '',
          ),
        );
      }
      return dados;
    });
  }

  static DateTime? _data(Object? valor) {
    final texto = textoOuNulo(valor);
    return texto == null ? null : DateTime.tryParse(texto);
  }

  @override
  Future<void> gravar(DadosDespesas dados) async {
    final faltando = ligacoesQueFaltam(dados);
    if (faltando.isNotEmpty) {
      throw PersistenciaException(
        'gravar despesas',
        causa:
            'o banco exige que toda conta esteja no cadastro e todo pagamento '
            'tenha a sua linha em "Contas do mês". Falta: '
            '${faltando.take(5).join('; ')}'
            '${faltando.length > 5 ? ' (e mais ${faltando.length - 5})' : ''}',
      );
    }
    await _banco.usar('gravar despesas', (conexao) async {
      await conexao.transactional((t) async {
        await t.execute('DELETE FROM pagamento_despesa');
        await t.execute('DELETE FROM conta_mes');
        await t.execute('DELETE FROM conta_despesa');
        final idConta = <String, int>{};
        for (final c in dados.contas) {
          final r = await t.execute(
            'INSERT INTO conta_despesa (nome, tipo, em_uso, observacao) '
            'VALUES (:nome, :tipo, :em_uso, :observacao)',
            {
              'nome': c.nome,
              'tipo': c.tipo.texto,
              'em_uso': c.emUso ? 1 : 0,
              'observacao': c.observacao,
            },
          );
          idConta[normalizar(c.nome)] = r.lastInsertID.toInt();
        }
        final idMes = <String, int>{};
        for (final m in dados.contasDoMes) {
          final r = await t.execute(
            'INSERT INTO conta_mes (id_conta_despesa, mes_referencia, valor, '
            'vencimento, observacao) VALUES (:conta, :mes, :valor, '
            ':vencimento, :observacao)',
            {
              'conta': idConta[normalizar(m.conta)],
              'mes': dataSql(DateTime(m.mes.ano, m.mes.mes)),
              'valor': arredondar(m.valor, 2),
              'vencimento': m.vencimento == null
                  ? null
                  : dataSql(m.vencimento!),
              'observacao': m.observacao,
            },
          );
          idMes[_chave(m.conta, m.mes)] = r.lastInsertID.toInt();
        }
        for (final p in dados.pagamentos) {
          await t.execute(
            'INSERT INTO pagamento_despesa (id_conta_mes, forma, valor, '
            'data_pagamento, numero_cheque, quem_recebeu, data_desconto, '
            'observacao) VALUES (:mes, :forma, :valor, :data, :numero, '
            ':quem, :desconto, :observacao)',
            {
              'mes': idMes[_chave(p.conta, p.mesDaConta)],
              'forma': p.forma.texto,
              'valor': arredondar(p.valor, 2),
              'data': p.data == null ? null : dataSql(p.data!),
              'numero': p.eCheque && p.numeroCheque.trim().isNotEmpty
                  ? p.numeroCheque.trim()
                  : null,
              'quem': p.quemRecebeu,
              'desconto': p.eCheque && p.dataDesconto != null
                  ? dataSql(p.dataDesconto!)
                  : null,
              'observacao': p.observacao,
            },
          );
        }
      });
    });
  }

  static String _chave(String conta, Competencia mes) =>
      '${normalizar(conta)}|${mes.iso}';
}

/// O que impede gravar no banco: conta do mês sem cadastro, pagamento sem
/// conta do mês, ou a mesma conta duas vezes no mesmo mês.
List<String> ligacoesQueFaltam(DadosDespesas dados) {
  final faltam = <String>[];
  final vistas = <String>{};
  for (final m in dados.contasDoMes) {
    if (dados.conta(m.conta) == null) {
      faltam.add('conta "${m.conta}" no cadastro');
    }
    if (!vistas.add('${normalizar(m.conta)}|${m.mes.iso}')) {
      faltam.add('"${m.chave}" aparece duas vezes em Contas do mês');
    }
  }
  for (final p in dados.pagamentos) {
    if (dados.contaDoMes(p.conta, p.mesDaConta) == null) {
      faltam.add('"${p.chave}" em Contas do mês');
    }
  }
  final nomes = <String>{};
  for (final c in dados.contas) {
    if (!nomes.add(normalizar(c.nome))) {
      faltam.add('conta "${c.nome}" repetida no cadastro');
    }
  }
  return faltam.toSet().toList();
}

/// Onde guardar as despesas: no MySQL quando ele está conectado; senão nos
/// CSVs de [pastaPadraoDeDespesas].
DespesasRepository escolherRepositorioDeDespesas(
  ConexaoMysql? conexao, {
  String pasta = pastaPadraoDeDespesas,
}) {
  return conexao == null
      ? DespesasRepositoryArquivo(pasta)
      : DespesasRepositoryMysql(conexao);
}
