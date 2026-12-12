import 'package:caderno_fazenda/cli/dados_exemplo.dart';
import 'package:caderno_fazenda/exceptions/agrogestor_exception.dart';
import 'package:caderno_fazenda/models/aplicacao.dart';
import 'package:caderno_fazenda/repositories/repositorios.dart';
import 'package:caderno_fazenda/services/aplicacao_service.dart';
import 'package:caderno_fazenda/services/dose_informada.dart';
import 'package:caderno_fazenda/services/manutencao_service.dart';
import 'package:caderno_fazenda/services/parametros_operacionais.dart';
import 'package:caderno_fazenda/services/talhao_service.dart';
import 'package:test/test.dart';

/// Registro de aplicação com tudo o que um usuário apressado pode digitar.
///
/// Regra de ouro conferida em todos os casos: ou grava uma aplicação que faz
/// sentido, ou recusa com um erro do sistema (AgroGestorException, que vira
/// uma frase na tela). Nunca um erro técnico ("Erro inesperado") e nunca
/// grava pela metade.
void main() {
  late Repositorios repos;
  late DadosExemplo ex;
  late AplicacaoService servico;

  setUp(() async {
    repos = Repositorios.memoria();
    ex = await garantirDadosExemplo(repos);
    servico = AplicacaoService(
      repos.operacoes,
      repos.aplicadores,
      repos.talhoes,
      repos.insumos,
      repos.aplicacoes,
      ParametrosOperacionais(toleranciaSobredosePercentual: 10),
    );
  });

  Future<Object?> registrar({
    DateTime? data,
    List<int>? talhoes,
    List<DoseInformada>? doses,
    double taxa = 20,
    double? chuva,
    String? observacao,
    int? operacao,
    int? aplicador,
  }) async {
    try {
      return await servico.registrar(
        data: data ?? DateTime(2026, 11, 10),
        operacaoId: operacao ?? ex.operacao.id!,
        aplicadorId: aplicador ?? ex.drone.id!,
        talhaoIds: talhoes ?? [ex.chico1.id!],
        doses:
            doses ??
            [
              DoseInformada(
                insumoId: ex.orkestra.id!,
                dosePrevista: 0.3,
                unidade: 'L/ha',
              ),
            ],
        taxaLitrosPorHa: taxa,
        horasAteChuva: chuva,
        observacao: observacao,
      );
    } on AgroGestorException catch (e) {
      return e;
    }
  }

  Future<int> totalGravado() async =>
      (await repos.aplicacoes.listarTodos()).length;

  group('taxa de calda (L/ha)', () {
    for (final taxa in [0.0, -1.0, -0.0, double.nan, double.infinity]) {
      test('recusa $taxa', () async {
        expect(await registrar(taxa: taxa), isA<AgroGestorException>());
        expect(await totalGravado(), 0);
      });
    }
    for (final taxa in [0.001, 1.0, 20.0, 400.0]) {
      test('aceita $taxa', () async {
        expect(await registrar(taxa: taxa), isNot(isA<AgroGestorException>()));
      });
    }
    test(
      'taxa absurda (1e20 L/ha) recusa com frase, sem erro técnico',
      () async {
        final r = await registrar(taxa: 1e20);
        expect(r, isA<AgroGestorException>());
        expect(await totalGravado(), 0);
      },
    );
    test(
      'taxa fora da realidade (50.000 L/ha) pede confirmação ou é recusada',
      skip:
          'PROBLEMA P7: 50.000 L/ha (digitou zeros a mais) é gravado sem '
          'aviso; drone usa ~10-20 L/ha e trator ~200-600 L/ha',
      () async {
        expect(await registrar(taxa: 50000), isA<AgroGestorException>());
      },
    );
  });

  group('doses', () {
    DoseInformada dose(double prevista, String unidade, {double? real}) =>
        DoseInformada(
          insumoId: ex.orkestra.id!,
          dosePrevista: prevista,
          unidade: unidade,
          doseRealizada: real,
        );

    for (final prevista in [0.0, -0.3, double.nan, double.infinity]) {
      test('recusa prevista $prevista', () async {
        expect(
          await registrar(doses: [dose(prevista, 'L/ha')]),
          isA<AgroGestorException>(),
        );
      });
    }
    for (final real in [-0.1, double.nan, double.negativeInfinity]) {
      test('recusa realizada $real', () async {
        expect(
          await registrar(doses: [dose(0.3, 'L/ha', real: real)]),
          isA<AgroGestorException>(),
        );
      });
    }
    test('realizada zero (não aplicou) é aceita', () async {
      expect(
        await registrar(doses: [dose(0.3, 'L/ha', real: 0)]),
        isNot(isA<AgroGestorException>()),
      );
    });

    const unidadesOk = [
      'L/ha',
      'l/ha',
      ' L/HA ',
      'mL/ha',
      'ml/ha',
      'kg/ha',
      'g/ha',
      'L/1000L',
    ];
    for (final u in unidadesOk) {
      test('unidade "$u" é entendida', () async {
        expect(
          await registrar(doses: [dose(0.3, u)]),
          isNot(isA<AgroGestorException>()),
        );
      });
    }
    const unidadesRuins = [
      '',
      ' ',
      'L',
      'kg',
      'litros',
      'L/alqueire',
      'cc/ha',
      '😀',
      'L/ha; DROP TABLE',
    ];
    for (final u in unidadesRuins) {
      test('unidade "$u" é recusada com frase', () async {
        expect(
          await registrar(doses: [dose(0.3, u)]),
          isA<AgroGestorException>(),
        );
      });
    }
    test('o mesmo produto duas vezes é recusado', () async {
      expect(
        await registrar(doses: [dose(0.3, 'L/ha'), dose(0.5, 'L/ha')]),
        isA<AgroGestorException>(),
      );
    });
    test('lista de doses vazia é recusada', () async {
      expect(await registrar(doses: []), isA<AgroGestorException>());
    });
    test('produto que não existe é recusado', () async {
      expect(
        await registrar(
          doses: [
            const DoseInformada(
              insumoId: 999999,
              dosePrevista: 1,
              unidade: 'L/ha',
            ),
          ],
        ),
        isA<AgroGestorException>(),
      );
    });
    test(
      'dose 1000 vezes a recomendada (vírgula esquecida) pede confirmação',
      skip:
          'PROBLEMA P8: dose realizada de 300 L/ha para uma prevista de 0,3 '
          'é gravada; aparece como sobredose, mas entra no estoque e no '
          'desperdício do ano inteiro',
      () async {
        expect(
          await registrar(doses: [dose(0.3, 'L/ha', real: 300)]),
          isA<AgroGestorException>(),
        );
      },
    );
  });

  group('talhões', () {
    test('lista vazia é recusada', () async {
      expect(await registrar(talhoes: []), isA<AgroGestorException>());
    });
    test('talhão repetido é recusado', () async {
      expect(
        await registrar(talhoes: [ex.chico1.id!, ex.chico1.id!]),
        isA<AgroGestorException>(),
      );
    });
    for (final id in [0, -1, 999999]) {
      test('talhão $id que não existe é recusado', () async {
        expect(await registrar(talhoes: [id]), isA<AgroGestorException>());
        expect(await totalGravado(), 0);
      });
    }
    test('operação e equipamento que não existem são recusados', () async {
      expect(await registrar(operacao: 999), isA<AgroGestorException>());
      expect(await registrar(aplicador: 999), isA<AgroGestorException>());
    });
  });

  group('chuva', () {
    for (final h in [-1.0, double.nan, double.infinity]) {
      test('recusa $h horas', () async {
        expect(await registrar(chuva: h), isA<AgroGestorException>());
      });
    }
    test('0 horas (choveu logo) pede reaplicação', () async {
      final r = await registrar(chuva: 0);
      expect(r, isNot(isA<AgroGestorException>()));
      final gravada = (await repos.aplicacoes.listarTodos()).single;
      expect(gravada.motivoReaplicacao, isNotNull);
    });
    test(
      'mais de 10.000 horas (mais de um ano) é recusado',
      skip:
          'PROBLEMA P9 (leve): horas até a chuva sem limite; o banco guarda '
          'DECIMAL(6,2), então 10.000 h ou mais falha só no MySQL, com '
          '"Erro de persistência"',
      () async {
        expect(await registrar(chuva: 10000), isA<AgroGestorException>());
      },
    );
  });

  group('datas', () {
    test('29/02 de ano bissexto é aceito', () async {
      expect(
        await registrar(data: DateTime(2028, 2, 29)),
        isNot(isA<AgroGestorException>()),
      );
    });
    test('horário do dia é descartado (só o dia fica)', () async {
      await registrar(data: DateTime(2026, 11, 10, 23, 59, 59));
      final a = (await repos.aplicacoes.listarTodos()).single;
      expect(a.data, DateTime(2026, 11, 10));
    });
    test(
      'data no futuro distante ou antes de 2000 é recusada',
      skip:
          'PROBLEMA P2: aplicação em 01/01/0026 ou em 2099 é gravada; some '
          'dos relatórios da safra certa sem ninguém perceber',
      () async {
        expect(
          await registrar(data: DateTime(26, 1, 1)),
          isA<AgroGestorException>(),
        );
        expect(
          await registrar(data: DateTime(2099, 1, 1)),
          isA<AgroGestorException>(),
        );
      },
    );
  });

  group('textos', () {
    test('observação só com espaços vira vazia', () async {
      await registrar(observacao: '   \n\t ');
      final a = (await repos.aplicacoes.listarTodos()).single;
      expect(a.observacao, isNull);
    });
    test('emoji e acentos na observação são guardados', () async {
      await registrar(observacao: 'Chuva forte ☔ à tarde, ç ã é');
      final a = (await repos.aplicacoes.listarTodos()).single;
      expect(a.observacao, 'Chuva forte ☔ à tarde, ç ã é');
    });
    test(
      'observação maior que a coluna do banco (255) é recusada com frase',
      skip:
          'PROBLEMA P6: nenhum texto tem limite de tamanho no programa; no '
          'MySQL, 256 letras ou mais dão "Erro de persistência" sem dizer o '
          'porquê (observação 255, nome de talhão 100, produto 150...)',
      () async {
        expect(
          await registrar(observacao: 'x' * 300),
          isA<AgroGestorException>(),
        );
      },
    );
  });

  group('ações repetidas e fora de ordem', () {
    test('registrar duas vezes igual grava duas (não há trava)', () async {
      await registrar();
      await registrar();
      expect(await totalGravado(), 2);
    });
    test(
      'o mesmo registro em sequência (duplo Enter) é avisado',
      skip:
          'PROBLEMA P10: duas aplicações idênticas (mesmo dia, talhões e '
          'produtos) são gravadas sem aviso; o estoque desconta duas vezes',
      () async {
        await registrar();
        expect(await registrar(), isA<AgroGestorException>());
      },
    );
    test('excluir a mesma aplicação duas vezes: a segunda avisa', () async {
      final r = await registrar();
      final id = (r! as dynamic).aplicacao.id as int;
      final manut = ManutencaoService(
        repos.areas,
        repos.talhoes,
        repos.insumos,
        repos.aplicadores,
        repos.operacoes,
        repos.aplicacoes,
      );
      await manut.excluirAplicacao(id);
      Object? segunda;
      try {
        await manut.excluirAplicacao(id);
      } on AgroGestorException catch (e) {
        segunda = e;
      }
      expect(segunda, isA<AgroGestorException>());
    });
    test('excluir talhão que tem aplicação é negado', () async {
      await registrar();
      final manut = ManutencaoService(
        repos.areas,
        repos.talhoes,
        repos.insumos,
        repos.aplicadores,
        repos.operacoes,
        repos.aplicacoes,
      );
      Object? erro;
      try {
        await manut.excluirTalhao(ex.chico1.id!);
      } on AgroGestorException catch (e) {
        erro = e;
      }
      expect(erro, isA<AgroGestorException>());
      expect(await repos.talhoes.buscarPorId(ex.chico1.id!), isNotNull);
    });
    test('excluir produto usado em aplicação é negado', () async {
      await registrar();
      final manut = ManutencaoService(
        repos.areas,
        repos.talhoes,
        repos.insumos,
        repos.aplicadores,
        repos.operacoes,
        repos.aplicacoes,
      );
      Object? erro;
      try {
        await manut.excluirInsumo(ex.orkestra.id!);
      } on AgroGestorException catch (e) {
        erro = e;
      }
      expect(erro, isA<AgroGestorException>());
    });
  });

  group('cadastro de talhão', () {
    late TalhaoService talhoes;
    setUp(() => talhoes = TalhaoService(repos.areas, repos.talhoes));

    Future<Object?> cadastrar(String nome, double ha) async {
      try {
        return await talhoes.cadastrar(
          areaId: ex.sede.id!,
          nome: nome,
          hectares: ha,
        );
      } on AgroGestorException catch (e) {
        return e;
      }
    }

    for (final ha in [0.0, -2.0, double.nan, double.infinity]) {
      test('recusa $ha ha', () async {
        expect(await cadastrar('Novo', ha), isA<AgroGestorException>());
      });
    }
    for (final nome in ['', '   ', '\n']) {
      test('recusa nome "${nome.replaceAll('\n', r'\n')}"', () async {
        expect(await cadastrar(nome, 1), isA<AgroGestorException>());
      });
    }
    test('nome repetido na mesma área é recusado', () async {
      expect(await cadastrar('Chico1', 1), isA<AgroGestorException>());
    });
    test(
      'nome repetido com outra caixa ("CHICO1", "chico1 ") é recusado',
      () async {
        expect(await cadastrar('CHICO1', 1), isA<AgroGestorException>());
        expect(await cadastrar('chico1 ', 1), isA<AgroGestorException>());
      },
    );
    test(
      'talhão maior que 10.000 ha pede confirmação',
      skip:
          'PROBLEMA P12 (leve): 28.000 ha (vírgula esquecida em 2,8) é aceito '
          'e distorce toda dose por hectare',
      () async {
        expect(await cadastrar('Grande', 28000), isA<AgroGestorException>());
      },
    );
  });

  test('modelo: aplicação sem talhão nem produto não existe', () {
    expect(
      () => Aplicacao(
        data: DateTime(2026),
        operacao: ex.operacao,
        aplicador: ex.drone,
        talhoes: const [],
        insumos: const [],
      ),
      throwsA(isA<AgroGestorException>()),
    );
  });
}
