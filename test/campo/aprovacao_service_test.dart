import 'package:caderno_fazenda/campo/aprovacao_service.dart';
import 'package:caderno_fazenda/campo/lancamento_campo.dart';
import 'package:caderno_fazenda/exceptions/dado_invalido_exception.dart';
import 'package:caderno_fazenda/exceptions/registro_nao_encontrado_exception.dart';
import 'package:test/test.dart';

import 'ajuda_campo.dart';

void main() {
  late AmbienteCampo a;
  setUp(() async => a = await AmbienteCampo.criar());

  test('lançamento recebido fica pendente e não vira aplicação', () async {
    final l = await a.aprovacao.receber(a.lancamento());
    expect(l.situacao, SituacaoLancamento.pendente);
    expect(await a.repos.aplicacoes.listarTodos(), isEmpty);
  });

  test('envio repetido com o mesmo código não duplica', () async {
    final primeiro = await a.aprovacao.receber(a.lancamento());
    final repetido = await a.aprovacao.receber(a.lancamento());
    expect(repetido.id, primeiro.id);
    expect(await a.campo.listarLancamentos(), hasLength(1));
  });

  test('recusa lançamento com talhão que não existe', () {
    final l = LancamentoCampo(
      codigo: 'codigo-teste-0002',
      usuarioId: a.trabalhador.id!,
      data: DateTime(2026, 12, 11),
      operacaoId: a.dados.operacao.id!,
      aplicadorId: a.dados.drone.id!,
      talhaoIds: [999],
      itens: [ItemLancamento(insumoId: 1, quantidade: 1, unidade: 'L')],
      enviadoEm: a.agora,
    );
    expect(
      a.aprovacao.receber(l),
      throwsA(isA<RegistroNaoEncontradoException>()),
    );
  });

  test('a dose por hectare é o total gasto dividido pela área', () async {
    final l = await a.aprovacao.receber(
      a.lancamento(
        itens: [
          ItemLancamento(
            insumoId: a.dados.boro.id,
            quantidade: 1400,
            unidade: 'g',
          ),
        ],
      ),
    );
    final s = await a.aprovacao.sugerir(l);
    expect(s.areaTotalHa, 2.8);
    expect(s.doses.single.dosePorHa, closeTo(0.5, 1e-9));
    expect(s.doses.single.unidade, 'kg/ha');
  });

  test('aprovar cria a aplicação com a dose calculada', () async {
    final l = await a.aprovacao.receber(a.lancamento());
    final r = await a.aprovacao.aprovar(l.id!, a.admin, taxaLitrosPorHa: 100);
    final aplicacoes = await a.repos.aplicacoes.listarTodos();
    expect(aplicacoes, hasLength(1));
    final item = aplicacoes.single.insumos.single;
    expect(item.doseRealizada, closeTo(1.5 / 2.8, 1e-9));
    expect(item.dosePrevista, closeTo(1.5 / 2.8, 1e-9));
    expect(aplicacoes.single.observacao, contains('Celular #${l.id} (Zé)'));

    final gravado = await a.campo.buscarLancamento(l.id!);
    expect(gravado!.situacao, SituacaoLancamento.aprovado);
    expect(gravado.aplicacaoId, r.aplicacao.id);
    expect(gravado.decididoPor, a.admin.id);
  });

  test('a correção vale para a aplicação e o original fica igual', () async {
    final l = await a.aprovacao.receber(a.lancamento());
    await a.aprovacao.aprovar(
      l.id!,
      a.admin,
      taxaLitrosPorHa: 100,
      dosesPrevistas: {a.dados.orkestra.id!: 0.5},
      correcao: CorrecaoLancamento(
        talhaoIds: [a.dados.chico1.id!, a.dados.chico2.id!],
      ),
    );
    final aplicacao = (await a.repos.aplicacoes.listarTodos()).single;
    expect(aplicacao.talhoes, hasLength(2));
    expect(aplicacao.insumos.single.dosePrevista, 0.5);
    final original = await a.campo.buscarLancamento(l.id!);
    expect(original!.talhaoIds, [a.dados.chico1.id]);
  });

  test('produto fora do cadastro precisa ser escolhido antes', () async {
    final l = await a.aprovacao.receber(
      a.lancamento(
        itens: [
          ItemLancamento(
            insumoId: null,
            produtoOutro: 'Produto novo',
            quantidade: 2,
            unidade: 'L',
          ),
        ],
      ),
    );
    await expectLater(
      a.aprovacao.aprovar(l.id!, a.admin, taxaLitrosPorHa: 100),
      throwsA(isA<DadoInvalidoException>()),
    );
    expect(await a.repos.aplicacoes.listarTodos(), isEmpty);
    expect((await a.campo.buscarLancamento(l.id!))!.pendente, isTrue);
  });

  test('recusar exige motivo e não cria aplicação', () async {
    final l = await a.aprovacao.receber(a.lancamento());
    await expectLater(
      a.aprovacao.recusar(l.id!, a.admin, '  '),
      throwsA(isA<DadoInvalidoException>()),
    );
    final recusado = await a.aprovacao.recusar(l.id!, a.admin, 'repetido');
    expect(recusado.situacao, SituacaoLancamento.recusado);
    expect(recusado.motivoRecusa, 'repetido');
    expect(await a.repos.aplicacoes.listarTodos(), isEmpty);
  });

  test('não decide duas vezes nem deixa trabalhador decidir', () async {
    final l = await a.aprovacao.receber(a.lancamento());
    await expectLater(
      a.aprovacao.recusar(l.id!, a.trabalhador, 'quero'),
      throwsA(isA<DadoInvalidoException>()),
    );
    await a.aprovacao.aprovar(l.id!, a.admin, taxaLitrosPorHa: 100);
    await expectLater(
      a.aprovacao.aprovar(l.id!, a.admin, taxaLitrosPorHa: 100),
      throwsA(isA<DadoInvalidoException>()),
    );
    expect(await a.repos.aplicacoes.listarTodos(), hasLength(1));
  });

  test('sugere a calda por hectare pelos tanques e a capacidade', () async {
    final l = await a.aprovacao.receber(a.lancamento(tanques: 2));
    final s = await a.aprovacao.sugerir(l);
    final capacidade = a.dados.drone.capacidadeMaximaL;
    if (capacidade == null) {
      expect(s.taxaSugeridaLPorHa, isNull);
    } else {
      expect(s.taxaSugeridaLPorHa, closeTo(2 * capacidade / 2.8, 1e-9));
    }
  });

  test('duas aprovações ao mesmo tempo criam uma aplicação só', () async {
    final l = await a.aprovacao.receber(a.lancamento());
    final resultados = await Future.wait([
      for (var i = 0; i < 2; i++)
        a.aprovacao
            .aprovar(l.id!, a.admin, taxaLitrosPorHa: 100)
            .then<Object?>((r) => r, onError: (Object e) => e),
    ]);
    expect(resultados.whereType<DadoInvalidoException>(), hasLength(1));
    expect(await a.repos.aplicacoes.listarTodos(), hasLength(1));
  });

  test('aprovar e recusar ao mesmo tempo: só um vale', () async {
    final l = await a.aprovacao.receber(a.lancamento());
    final resultados = await Future.wait<Object?>([
      a.aprovacao
          .aprovar(l.id!, a.admin, taxaLitrosPorHa: 100)
          .then<Object?>((r) => r, onError: (Object e) => e),
      a.aprovacao
          .recusar(l.id!, a.admin, 'errado')
          .then<Object?>((r) => r, onError: (Object e) => e),
    ]);
    expect(resultados.whereType<DadoInvalidoException>(), hasLength(1));
    final gravado = await a.campo.buscarLancamento(l.id!);
    final aplicacoes = await a.repos.aplicacoes.listarTodos();
    expect(
      gravado!.situacao == SituacaoLancamento.aprovado,
      aplicacoes.length == 1,
    );
  });

  test(
    'se o registro da aplicação falha, o lançamento volta a pendente',
    () async {
      final l = await a.aprovacao.receber(a.lancamento());
      await expectLater(
        a.aprovacao.aprovar(l.id!, a.admin, taxaLitrosPorHa: 0),
        throwsA(isA<DadoInvalidoException>()),
      );
      final gravado = await a.campo.buscarLancamento(l.id!);
      expect(gravado!.pendente, isTrue);
      expect(gravado.decididoPor, isNull);
      await a.aprovacao.aprovar(l.id!, a.admin, taxaLitrosPorHa: 100);
      expect(await a.repos.aplicacoes.listarTodos(), hasLength(1));
    },
  );
}
