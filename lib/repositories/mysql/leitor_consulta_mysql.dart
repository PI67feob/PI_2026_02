import 'package:caderno_fazenda/repositories/memoria/estoque_auditoria_memoria.dart';
import 'package:caderno_fazenda/repositories/mysql/ajuda_mysql.dart';
import 'package:caderno_fazenda/repositories/mysql/conexao_mysql.dart';

/// Entrada física de produto vinda do banco para cálculo do saldo no galpão.
typedef EntradaFisicaCompra = ({
  int insumoId,
  double quantidade,
  String unidadeMedida,
});

/// Leituras auxiliares no MySQL para compor o estoque físico e o histórico de
/// auditoria das aplicações, e a gravação da entrada de produto no galpão.
///
/// Não lê valores financeiros, notas fiscais nem dados de compra em reais.
class LeitorConsultaMysql {
  final ConexaoMysql _banco;

  LeitorConsultaMysql(this._banco);

  /// Lê apenas as quantidades físicas e unidades da tabela `item_compra`
  /// para somar o total de insumos que entraram no galpão.
  ///
  /// Se o banco falhar, lança `PersistenciaException`: devolver uma lista
  /// vazia faria todo produto aparecer como "Falta repor", sem aviso.
  Future<List<EntradaFisicaCompra>> lerEntradasFisicasCompras() {
    return _banco.usar('consultar entradas de insumos', (conexao) async {
      final resultado = await conexao.execute(
        'SELECT id_insumo, quantidade, unidade_medida '
        'FROM item_compra ORDER BY id_item_compra',
      );
      return [
        for (final linha in resultado.rows) _paraEntradaFisica(linha.assoc()),
      ];
    });
  }

  /// Texto que marca, em `compra.numero_nota`, a compra criada por uma
  /// entrada no galpão feita pelo programa (e não por uma nota de verdade).
  static const marcaEntradaGalpao = 'Entrada no galpão';

  /// Grava uma entrada de produto no galpão: uma `compra` com um
  /// `item_compra`, numa transação. É de `item_compra` que
  /// [lerEntradasFisicasCompras] tira o que entrou, então a entrada passa a
  /// contar no estoque e não some quando o programa fecha.
  ///
  /// [quantidadeBase] já vem em litros ([unidadeBase] `L`) ou quilos (`kg`).
  /// A observação vai junto em `numero_nota` (a tabela `compra` não tem
  /// coluna própria), cortada nos 50 caracteres da coluna. Devolve o id do
  /// `item_compra`.
  Future<int> gravarEntradaGalpao({
    required int insumoId,
    required double quantidadeBase,
    required String unidadeBase,
    required DateTime data,
    String? observacao,
  }) {
    final unidade = switch (unidadeBase.split('/').first) {
      'L' => 'litro',
      'kg' => 'kg',
      _ => throw ArgumentError.value(unidadeBase, 'unidadeBase'),
    };
    final obs = observacao?.trim() ?? '';
    var nota = obs.isEmpty ? marcaEntradaGalpao : '$marcaEntradaGalpao - $obs';
    if (nota.length > 50) {
      nota = '${nota.substring(0, 47)}...';
    }
    return _banco.usar('gravar entrada no galpão', (conexao) async {
      return conexao.transactional((t) async {
        final idCompra = await inserirLinha(t, 'compra', {
          'data_compra': dataSql(data),
          'numero_nota': nota,
        });
        return inserirLinha(t, 'item_compra', {
          'id_compra': idCompra,
          'id_insumo': insumoId,
          'quantidade': arredondar(quantidadeBase, 3),
          'unidade_medida': unidade,
          'preco_unitario': null,
        });
      });
    });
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
