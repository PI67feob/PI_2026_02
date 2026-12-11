import 'package:caderno_fazenda/repositories/memoria/estoque_auditoria_memoria.dart';
import 'package:caderno_fazenda/repositories/mysql/ajuda_mysql.dart';
import 'package:caderno_fazenda/repositories/mysql/conexao_mysql.dart';

/// Entrada física de produto vinda do banco para cálculo do saldo no galpão.
typedef EntradaFisicaCompra = ({
  int insumoId,
  double quantidade,
  String unidadeMedida,
});

/// Leituras auxiliares somente-leitura no MySQL para compor o estoque físico
/// e o histórico de auditoria das aplicações.
///
/// Não lê valores financeiros, notas fiscais nem dados de compra em reais.
class LeitorConsultaMysql {
  final ConexaoMysql _banco;

  LeitorConsultaMysql(this._banco);

  /// Lê apenas as quantidades físicas e unidades da tabela `item_compra`
  /// para somar o total de insumos que entraram no galpão.
  Future<List<EntradaFisicaCompra>> lerEntradasFisicasCompras() async {
    try {
      return await _banco.usar('consultar entradas de insumos', (
        conexao,
      ) async {
        final resultado = await conexao.execute(
          'SELECT id_insumo, quantidade, unidade_medida '
          'FROM item_compra ORDER BY id_item_compra',
        );
        return [
          for (final linha in resultado.rows) _paraEntradaFisica(linha.assoc()),
        ];
      });
    } catch (_) {
      return const [];
    }
  }

  /// Lê as últimas alterações registradas pelos triggers na tabela
  /// `historico_alteracoes`.
  Future<List<EventoAuditoria>> lerHistoricoAlteracoes({
    int limite = 30,
  }) async {
    final seguro = limite < 1 ? 1 : (limite > 200 ? 200 : limite);
    try {
      return await _banco.usar('consultar histórico de alterações', (
        conexao,
      ) async {
        final resultado = await conexao.execute(
          'SELECT id_historico, tabela_afetada, chave_registro, acao, '
          'usuario, data_hora '
          'FROM historico_alteracoes ORDER BY id_historico DESC LIMIT :limite',
          {'limite': seguro},
        );
        return [for (final linha in resultado.rows) _paraEvento(linha.assoc())];
      });
    } catch (_) {
      return const [];
    }
  }

  EntradaFisicaCompra _paraEntradaFisica(Map<String, dynamic> linha) {
    return (
      insumoId: inteiro(linha['id_insumo']),
      quantidade: decimal(linha['quantidade']),
      unidadeMedida: linha['unidade_medida'].toString(),
    );
  }

  EventoAuditoria _paraEvento(Map<String, dynamic> linha) {
    final tabela = linha['tabela_afetada'].toString();
    final chave = linha['chave_registro'].toString();
    final acaoBruta = linha['acao'].toString();
    final acao = switch (acaoBruta) {
      'INSERT' => 'CADASTRO',
      'UPDATE' => 'ALTERAÇÃO',
      'DELETE' => 'EXCLUSÃO',
      _ => acaoBruta,
    };
    return EventoAuditoria(
      id: inteiro(linha['id_historico']),
      dataHora: DateTime.parse(linha['data_hora'].toString()),
      tabela: tabela,
      chaveRegistro: chave,
      acao: acao,
      resumo: '$acao em $tabela (registro $chave)',
      origem: linha['usuario'].toString(),
    );
  }
}
