import 'package:caderno_fazenda/exceptions/dado_invalido_exception.dart';
import 'package:caderno_fazenda/models/entidade.dart';
import 'package:caderno_fazenda/models/validacoes.dart';

/// Situação de um lançamento que veio do celular.
enum SituacaoLancamento {
  /// Chegou e espera o administrador. Não conta no estoque.
  pendente('pendente'),

  /// Virou aplicação de verdade (tabela `aplicacao`).
  aprovado('aprovado'),

  /// O administrador recusou, com um motivo. Não conta no estoque.
  recusado('recusado');

  /// Texto gravado no banco (coluna `situacao`).
  final String codigo;

  const SituacaoLancamento(this.codigo);

  /// Converte o texto do banco na situação. Lança [DadoInvalidoException].
  static SituacaoLancamento deCodigo(String codigo) {
    for (final s in values) {
      if (s.codigo == codigo.trim().toLowerCase()) {
        return s;
      }
    }
    throw DadoInvalidoException('situação', 'desconhecida: $codigo');
  }
}

/// Maior quantidade aceita num produto (a coluna é DECIMAL(10,3)).
const quantidadeMaxima = 9999999.999;

/// Ano mais antigo aceito numa data de aplicação.
const anoMinimo = 2000;

/// Lê uma data no formato AAAA-MM-DD, conferindo se o dia existe (30/02 não
/// vira 02/03) e se o ano é de [anoMinimo] em diante. Lança
/// [DadoInvalidoException] com a frase para a tela.
DateTime lerDataIso(String texto) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(texto.trim());
  if (m == null) {
    throw DadoInvalidoException('data', 'use o formato AAAA-MM-DD');
  }
  final ano = int.parse(m.group(1)!);
  final mes = int.parse(m.group(2)!);
  final dia = int.parse(m.group(3)!);
  final data = DateTime(ano, mes, dia);
  if (data.year != ano || data.month != mes || data.day != dia) {
    throw DadoInvalidoException('data', 'o dia $texto não existe');
  }
  if (ano < anoMinimo) {
    throw DadoInvalidoException('data', 'use uma data de $anoMinimo em diante');
  }
  return data;
}

/// Medidas que o trabalhador pode usar para dizer quanto gastou.
const unidadesDeQuantidade = ['L', 'mL', 'kg', 'g'];

/// Um produto do lançamento: quanto foi gasto no total, do jeito que o
/// trabalhador sabe (ex.: 1,5 L de herbicida na calda toda).
class ItemLancamento {
  /// Insumo do cadastro. Nulo quando o produto ainda não está cadastrado e o
  /// trabalhador escreveu o nome em [produtoOutro].
  final int? insumoId;

  /// Nome escrito pelo trabalhador quando o produto não estava na lista.
  final String? produtoOutro;

  /// Quantidade total gasta, maior que zero.
  final double quantidade;

  /// Uma de [unidadesDeQuantidade].
  final String unidade;

  /// Cria o item. Lança [DadoInvalidoException] para quantidade ou medida
  /// inválida, ou se não houver nem insumo nem nome do produto.
  ItemLancamento({
    required this.insumoId,
    required this.quantidade,
    required this.unidade,
    String? produtoOutro,
  }) : produtoOutro = textoOpcional(produtoOutro) {
    if (insumoId == null && this.produtoOutro == null) {
      throw DadoInvalidoException('produto', 'escolha um produto da lista');
    }
    if (!quantidade.isFinite || quantidade <= 0) {
      throw DadoInvalidoException('quantidade', 'deve ser maior que zero');
    }
    if (quantidade > quantidadeMaxima) {
      throw DadoInvalidoException('quantidade', 'número grande demais');
    }
    if ((this.produtoOutro?.length ?? 0) > 80) {
      throw DadoInvalidoException('nome do produto', 'use até 80 letras');
    }
    if (!unidadesDeQuantidade.contains(unidade)) {
      throw DadoInvalidoException(
        'medida',
        'use ${unidadesDeQuantidade.join(', ')}',
      );
    }
  }

  /// `true` se a medida é de volume (L ou mL); `false` se é de massa.
  bool get liquido => unidade == 'L' || unidade == 'mL';

  /// A quantidade em L (líquido) ou kg (sólido).
  double get quantidadeBase =>
      (unidade == 'mL' || unidade == 'g') ? quantidade / 1000 : quantidade;
}

/// Uma aplicação anotada no celular, esperando aprovação (tabela
/// `lancamento_campo`).
///
/// Fica separada da tabela `aplicacao` de propósito: estoque, desperdício e
/// BI só leem `aplicacao`, então nada do que está aqui conta antes de o
/// administrador aprovar. Ao aprovar, [aplicacaoId] guarda a aplicação criada.
class LancamentoCampo extends Entidade {
  /// Código gerado no celular. Se o envio cair e for repetido, o servidor
  /// reconhece o código e não grava duas vezes.
  final String codigo;

  /// Quem enviou.
  final int usuarioId;

  /// Dia da aplicação, sem horário.
  final DateTime data;

  /// Tipo de trabalho (pulverização, adubação...).
  final int operacaoId;

  /// Equipamento usado.
  final int aplicadorId;

  /// Talhões onde aplicou (ao menos um).
  final List<int> talhaoIds;

  /// Produtos e quanto foi gasto (ao menos um).
  final List<ItemLancamento> itens;

  /// Quantas bombas ou tanques foram usados, se o trabalhador informou.
  final double? tanques;

  /// Horas entre o fim da aplicação e a chuva; nulo se não choveu.
  final double? horasAteChuva;

  /// Observação livre do trabalhador.
  final String? observacao;

  /// Quando chegou no servidor.
  final DateTime enviadoEm;

  /// Pendente, aprovado ou recusado.
  SituacaoLancamento situacao;

  /// Motivo da recusa, que o trabalhador vê no celular.
  String? motivoRecusa;

  /// Administrador que aprovou ou recusou.
  int? decididoPor;

  /// Quando foi aprovado ou recusado.
  DateTime? decididoEm;

  /// Aplicação criada na aprovação.
  int? aplicacaoId;

  /// Cria o lançamento. Lança [DadoInvalidoException] se faltar código,
  /// talhão ou produto, ou se um número for negativo.
  LancamentoCampo({
    required String codigo,
    required this.usuarioId,
    required DateTime data,
    required this.operacaoId,
    required this.aplicadorId,
    required List<int> talhaoIds,
    required List<ItemLancamento> itens,
    required this.enviadoEm,
    this.tanques,
    this.horasAteChuva,
    String? observacao,
    this.situacao = SituacaoLancamento.pendente,
    this.motivoRecusa,
    this.decididoPor,
    this.decididoEm,
    this.aplicacaoId,
    super.id,
  }) : codigo = _codigoValido(codigo),
       data = DateTime(data.year, data.month, data.day),
       talhaoIds = List.unmodifiable(talhaoIds.toSet()),
       itens = List.unmodifiable(itens),
       observacao = textoOpcional(observacao) {
    if (this.talhaoIds.isEmpty) {
      throw DadoInvalidoException('talhões', 'escolha ao menos um talhão');
    }
    if (this.itens.isEmpty) {
      throw DadoInvalidoException('produtos', 'informe ao menos um produto');
    }
    if (tanques != null && (!tanques!.isFinite || tanques! <= 0)) {
      throw DadoInvalidoException('tanques', 'deve ser maior que zero');
    }
    if (tanques != null && tanques! > 999999.99) {
      throw DadoInvalidoException('tanques', 'número grande demais');
    }
    if (horasAteChuva != null &&
        (!horasAteChuva!.isFinite || horasAteChuva! < 0)) {
      throw DadoInvalidoException('horas até a chuva', 'não pode ser negativa');
    }
    if (horasAteChuva != null && horasAteChuva! > 9999.99) {
      throw DadoInvalidoException('horas até a chuva', 'número grande demais');
    }
    if (this.data.year < anoMinimo) {
      throw DadoInvalidoException(
        'data',
        'use uma data de $anoMinimo em diante',
      );
    }
    if ((this.observacao?.length ?? 0) > 255) {
      throw DadoInvalidoException('observação', 'use até 255 letras');
    }
  }

  static String _codigoValido(String codigo) {
    final texto = codigo.trim();
    if (!RegExp(r'^[A-Za-z0-9-]{8,64}$').hasMatch(texto)) {
      throw DadoInvalidoException('código', 'código do celular inválido');
    }
    return texto;
  }

  /// `true` enquanto espera o administrador.
  bool get pendente => situacao == SituacaoLancamento.pendente;
}
