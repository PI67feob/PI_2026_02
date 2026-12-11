import 'dart:io';

import 'package:caderno_fazenda/notas/compras_repository.dart';
import 'package:caderno_fazenda/notas/item_nota.dart';
import 'package:test/test.dart';

void main() {
  late Directory pasta;
  setUp(() => pasta = Directory.systemTemp.createTempSync('compras_'));
  tearDown(() => pasta.deleteSync(recursive: true));

  test('o arquivo guarda as compras entre uma abertura e outra', () async {
    final caminho = '${pasta.path}/dados/notas.csv';
    final repo = ComprasRepositoryArquivo(caminho);
    expect(await repo.listarTodos(), isEmpty);
    final gravados = await repo.adicionar([
      ItemNota(produto: 'Milho', valorTotal: 10, data: DateTime(2026, 1, 2)),
      ItemNota(produto: 'Sal', valorTotal: 5),
    ]);
    expect(gravados.map((i) => i.id), [1, 2]);
    await repo.atualizar(gravados.first.copiar(produto: 'Milho em grão'));
    expect(await repo.remover(2), isTrue);

    final reaberto = ComprasRepositoryArquivo(caminho);
    final itens = await reaberto.listarTodos();
    expect(itens.single.produto, 'Milho em grão');
    expect(itens.single.data, DateTime(2026, 1, 2));
    expect(File('$caminho.tmp').existsSync(), isFalse);
  });

  test('memória troca tudo e recomeça os ids', () async {
    final repo = ComprasRepositoryMemoria();
    await repo.adicionar([ItemNota(produto: 'A')]);
    await repo.substituirTudo([ItemNota(produto: 'B'), ItemNota(produto: 'C')]);
    final itens = await repo.listarTodos();
    expect(itens.map((i) => i.produto), ['B', 'C']);
    expect(itens.first.id, 1);
  });

  test('produto vazio e valor negativo são recusados', () {
    expect(() => ItemNota(produto: '  '), throwsA(anything));
    expect(() => ItemNota(produto: 'X', valorTotal: -1), throwsA(anything));
  });
}
