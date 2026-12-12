@Tags(['mysql'])
library;

import 'dart:io';

import 'package:caderno_fazenda/campo/aprovacao_service.dart';
import 'package:caderno_fazenda/campo/autenticacao.dart';
import 'package:caderno_fazenda/campo/campo_repository_mysql.dart';
import 'package:caderno_fazenda/campo/lancamento_campo.dart';
import 'package:caderno_fazenda/campo/usuario_campo.dart';
import 'package:caderno_fazenda/exceptions/dado_invalido_exception.dart';
import 'package:caderno_fazenda/models/area.dart';
import 'package:caderno_fazenda/models/bomba_costal.dart';
import 'package:caderno_fazenda/models/insumo.dart';
import 'package:caderno_fazenda/models/operacao.dart';
import 'package:caderno_fazenda/models/talhao.dart';
import 'package:caderno_fazenda/repositories/configuracao_banco.dart';
import 'package:caderno_fazenda/repositories/mysql/conexao_mysql.dart';
import 'package:caderno_fazenda/repositories/repositorios.dart';
import 'package:caderno_fazenda/services/parametros_operacionais.dart';
import 'package:test/test.dart';

/// Registro pelo celular num MySQL de verdade (`banco/lancamentos_campo.sql`):
/// grava com "Outros", várias pessoas e vários equipamentos, lê de volta e
/// aprova. Cria cadastros com nomes únicos e não apaga nada da fazenda, mas
/// só roda com `CADERNO_TESTE_PODE_APAGAR=sim` (banco de teste), porque
/// deixa linhas de teste para trás.
void main() {
  final amb = Platform.environment;
  final pode =
      (amb['DB_HOST'] ?? '').isNotEmpty &&
      amb['CADERNO_TESTE_PODE_APAGAR'] == 'sim';

  group(
    'registro pelo celular no MySQL',
    skip: pode ? null : 'precisa de DB_HOST e CADERNO_TESTE_PODE_APAGAR=sim',
    () {
      late ConexaoMysql banco;
      late Repositorios repos;
      late CampoRepositoryMysql campo;
      late AprovacaoService aprovacao;
      late UsuarioCampo ze;
      late UsuarioCampo tiao;
      late UsuarioCampo chefe;
      late Area area;
      late Talhao talhao;
      late Operacao operacao;
      late int bomba1;
      late int bomba2;
      late Insumo insumo;
      final sufixo = DateTime.now().microsecondsSinceEpoch.toString();

      setUpAll(() async {
        banco = await ConexaoMysql.abrir(ConfiguracaoBanco.doAmbiente());
        repos = Repositorios.mysql(banco);
        campo = CampoRepositoryMysql(banco);
        final auth = Autenticacao(
          campo,
          chaveAssinatura: 'chave-de-teste-com-mais-de-16',
          voltas: 10,
        );
        ze = await auth.criarUsuario(
          nome: 'Zé $sufixo',
          papel: PapelUsuario.trabalhador,
          segredo: '123456',
        );
        tiao = await auth.criarUsuario(
          nome: 'Tião $sufixo',
          papel: PapelUsuario.trabalhador,
          segredo: '654321',
        );
        chefe = await auth.criarUsuario(
          nome: 'Chefe $sufixo',
          papel: PapelUsuario.administrador,
          segredo: 'senha-forte',
        );
        area = await repos.areas.salvar(Area(nome: 'Área $sufixo'));
        talhao = await repos.talhoes.salvar(
          Talhao(nome: 'Talhão $sufixo', hectares: 2.5, area: area),
        );
        operacao = await repos.operacoes.salvar(
          Operacao(descricao: 'Pulverização $sufixo'),
        );
        bomba1 = (await repos.aplicadores.salvar(
          BombaCostal(modelo: 'A $sufixo', capacidadeMaximaL: 20),
        )).id!;
        bomba2 = (await repos.aplicadores.salvar(
          BombaCostal(modelo: 'B $sufixo', capacidadeMaximaL: 20),
        )).id!;
        insumo = await repos.insumos.salvar(
          Insumo(nome: 'Produto $sufixo', tipo: 'Fungicida'),
        );
        aprovacao = AprovacaoService(
          campo,
          repos,
          parametros: () =>
              ParametrosOperacionais(toleranciaSobredosePercentual: 10),
        );
      });

      tearDownAll(() async => banco.fechar());

      test('grava "Outros", pessoas e equipamentos e lê igual', () async {
        final l = await aprovacao.receber(
          LancamentoCampo(
            codigo: 'mysql-outros-$sufixo',
            usuarioId: ze.id!,
            data: DateTime(2026, 12, 11),
            areaId: area.id,
            operacaoId: null,
            operacaoOutro: 'Capina "química" ção',
            aplicadorIds: [bomba1, bomba2],
            aplicadorOutro: 'Bomba do vizinho',
            talhaoIds: [talhao.id!],
            talhaoOutro: "Baixada d'água",
            trabalhadorIds: [tiao.id!],
            trabalhadorOutro: 'Zé da diária 🌱',
            itens: [
              ItemLancamento(
                insumoId: insumo.id,
                quantidade: 1.5,
                unidade: 'L',
              ),
              ItemLancamento(
                insumoId: null,
                produtoOutro: 'Roundup',
                quantidade: 500,
                unidade: 'mL',
              ),
            ],
            enviadoEm: DateTime(2026, 12, 11, 17, 30),
          ),
        );
        final lido = (await campo.buscarLancamento(l.id!))!;
        expect(lido.areaId, area.id);
        expect(lido.operacaoId, isNull);
        expect(lido.operacaoOutro, 'Capina "química" ção');
        expect(lido.aplicadorIds, unorderedEquals([bomba1, bomba2]));
        expect(lido.aplicadorOutro, 'Bomba do vizinho');
        expect(lido.talhaoOutro, "Baixada d'água");
        expect(lido.trabalhadorIds, unorderedEquals([ze.id, tiao.id]));
        expect(lido.trabalhadorOutro, 'Zé da diária 🌱');
        expect(lido.itens.last.produtoOutro, 'Roundup');
        expect(lido.foraDoCadastro, hasLength(4));

        // Reenvio do mesmo código (sinal caiu): devolve o mesmo.
        final deNovo = await aprovacao.receber(
          LancamentoCampo(
            codigo: 'mysql-outros-$sufixo',
            usuarioId: ze.id!,
            data: DateTime(2026, 12, 11),
            operacaoId: operacao.id,
            aplicadorIds: [bomba1],
            talhaoIds: [talhao.id!],
            itens: [
              ItemLancamento(insumoId: insumo.id, quantidade: 1, unidade: 'L'),
            ],
            enviadoEm: DateTime(2026, 12, 11, 17, 31),
          ),
        );
        expect(deNovo.id, l.id);

        // Sem resolver não aprova; resolvido, aprova uma vez só mesmo com
        // dois cliques ao mesmo tempo.
        await expectLater(
          aprovacao.aprovar(l.id!, chefe, taxaLitrosPorHa: 100),
          throwsA(isA<DadoInvalidoException>()),
        );
        final correcao = CorrecaoLancamento(
          operacaoId: operacao.id,
          talhaoIds: [talhao.id!],
          aplicadorIds: [bomba1, bomba2],
          itens: [
            ItemLancamento(insumoId: insumo.id, quantidade: 1.5, unidade: 'L'),
          ],
        );
        final resultados = await Future.wait([
          for (var i = 0; i < 2; i++)
            aprovacao
                .aprovar(l.id!, chefe, taxaLitrosPorHa: 100, correcao: correcao)
                .then<Object?>((r) => r, onError: (Object e) => e),
        ]);
        expect(resultados.whereType<DadoInvalidoException>(), hasLength(1));
        final aprovado = (await campo.buscarLancamento(l.id!))!;
        expect(aprovado.situacao, SituacaoLancamento.aprovado);
        final aplicacao = await repos.aplicacoes.buscarPorId(
          aprovado.aplicacaoId!,
        );
        expect(aplicacao!.observacao, contains('Tião $sufixo'));
        expect(aplicacao.observacao, contains('Zé da diária'));
      });

      test('banco recusa lançamento sem trabalho nenhum', () async {
        // A regra do CHECK no banco vale mesmo se o código falhar.
        await expectLater(
          banco.usar('teste', (c) async {
            await c.execute(
              'INSERT INTO lancamento_campo (codigo, id_usuario_campo, '
              'data_aplicacao, enviado_em) VALUES '
              "('sem-trabalho-$sufixo', ${ze.id}, '2026-12-11', NOW())",
            );
          }),
          throwsA(anything),
        );
      });
    },
  );
}
