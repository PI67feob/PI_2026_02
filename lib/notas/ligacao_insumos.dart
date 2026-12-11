import 'package:caderno_fazenda/models/insumo.dart';
import 'package:caderno_fazenda/notas/item_nota.dart';
import 'package:caderno_fazenda/notas/texto_simples.dart';

/// Um insumo que aparece nas compras (espécie "Insumos"), com o que foi gasto
/// nele e o insumo do Caderno de Campo que corresponde a ele, se houver.
class InsumoComprado {
  final String produto;

  /// Tipo sugerido para o cadastro: a Descrição da planilha (Herbicida...).
  final String tipo;
  final List<ItemNota> compras;
  final Insumo? cadastrado;

  const InsumoComprado(this.produto, this.tipo, this.compras, this.cadastrado);

  double get totalGasto => compras.fold(0.0, (s, c) => s + (c.valorTotal ?? 0));

  /// Soma das quantidades por unidade ("120 L", "50 kg").
  Map<String, double> get quantidades {
    final mapa = <String, double>{};
    for (final c in compras) {
      if (c.quantidade != null) {
        mapa[c.unidadeCurta] = (mapa[c.unidadeCurta] ?? 0) + c.quantidade!;
      }
    }
    return mapa;
  }
}

bool _ehInsumo(ItemNota item) => normalizar(item.especie) == 'INSUMOS';

/// Um insumo cadastrado corresponde a um produto comprado quando todas as
/// palavras do nome do insumo aparecem no nome do produto (ou o contrário):
/// "Verango Prime" casa com "Verango prime 1L".
Insumo? insumoCorrespondente(String produto, List<Insumo> cadastro) {
  final doProduto = palavras(produto).toSet();
  if (doProduto.isEmpty) {
    return null;
  }
  for (final insumo in cadastro) {
    final doInsumo = palavras(insumo.nome).toSet();
    if (doInsumo.isEmpty) {
      continue;
    }
    if (doProduto.containsAll(doInsumo) || doInsumo.containsAll(doProduto)) {
      return insumo;
    }
  }
  return null;
}

/// Junta as compras de insumo (espécie "Insumos") por produto e diz qual
/// insumo do Caderno de Campo corresponde a cada um. Os que não têm
/// correspondente podem ser cadastrados direto pelo menu.
List<InsumoComprado> insumosComprados(
  List<ItemNota> compras,
  List<Insumo> cadastro,
) {
  final grupos = <String, List<ItemNota>>{};
  for (final c in compras.where(_ehInsumo)) {
    grupos.putIfAbsent(normalizar(c.produto), () => []).add(c);
  }
  final lista = [
    for (final g in grupos.values)
      InsumoComprado(
        g.first.produto,
        g.first.descricao.isEmpty ? 'Insumo' : g.first.descricao,
        g,
        insumoCorrespondente(g.first.produto, cadastro),
      ),
  ];
  lista.sort((a, b) => b.totalGasto.compareTo(a.totalGasto));
  return lista;
}
