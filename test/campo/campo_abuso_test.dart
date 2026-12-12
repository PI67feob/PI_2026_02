import 'dart:convert';

import 'package:caderno_fazenda/campo/autenticacao.dart';
import 'package:caderno_fazenda/campo/lancamento_campo.dart';
import 'package:caderno_fazenda/campo/servidor_campo.dart';
import 'package:caderno_fazenda/campo/usuario_campo.dart';
import 'package:caderno_fazenda/exceptions/agrogestor_exception.dart';
import 'package:test/test.dart';

import 'ajuda_campo.dart';

/// Registro pelo celular com usuário e rede capazes de tudo: PIN chutado,
/// JSON torto, sessão adulterada, envio repetido, números absurdos.
///
/// Casos com `skip: 'PROBLEMA Cn ...'` mostram o que hoje está errado.
void main() {
  late AmbienteCampo a;
  setUp(() async => a = await AmbienteCampo.criar());

  Future<RespostaCampo> post(
    String caminho,
    Object? corpo, {
    String? sessao,
    String origem = '10.0.0.1',
  }) => a.servidor.responder(
    PedidoCampo(
      'POST',
      caminho,
      corpo: corpo is String ? corpo : jsonEncode(corpo),
      sessao: sessao,
      origem: origem,
    ),
  );

  Future<String> entrar(int id, String segredo) async {
    final r = await post('/api/entrar', {'usuarioId': id, 'segredo': segredo});
    expect(r.status, 200, reason: '${r.json}');
    return r.novaSessao!;
  }

  Map<String, Object?> lanc({
    String codigo = 'codigo-abuso-0001',
    Object? data = '2026-12-11',
    Object? quantidade = '1,5',
    Object? unidade = 'L',
    Object? talhoes,
    Object? tanques,
    Object? chuva,
    Object? obs,
  }) => {
    'codigo': codigo,
    'data': data,
    'operacaoId': a.dados.operacao.id,
    'aplicadorId': a.dados.drone.id,
    'talhaoIds': talhoes ?? [a.dados.chico1.id],
    'itens': [
      {
        'insumoId': a.dados.orkestra.id,
        'quantidade': quantidade,
        'unidade': unidade,
      },
    ],
    'tanques': tanques,
    'horasAteChuva': chuva,
    'observacao': obs,
  };

  group('PIN', () {
    for (final pin in ['', '123', '1234567', 'abcd', '12 34', '١٢٣٤', '12.4']) {
      test('PIN fraco ou estranho "$pin" é recusado ao criar', () {
        expect(
          () => Autenticacao.validarSegredo(PapelUsuario.trabalhador, pin),
          throwsA(isA<AgroGestorException>()),
        );
      });
    }
    test(
      '5 PINs errados bloqueiam, e nem o certo entra durante o bloqueio',
      () async {
        for (var i = 0; i < 5; i++) {
          final r = await post('/api/entrar', {
            'usuarioId': a.trabalhador.id,
            'segredo': '000$i',
          });
          expect(r.status, 401);
        }
        final certo = await post('/api/entrar', {
          'usuarioId': a.trabalhador.id,
          'segredo': '1234',
        });
        expect(certo.status, 401);
        a.agora = a.agora.add(const Duration(minutes: 16));
        expect(await entrar(a.trabalhador.id!, '1234'), isNotEmpty);
      },
    );
    test('20 erros do mesmo aparelho travam o aparelho', () async {
      for (var i = 0; i < 20; i++) {
        await post('/api/entrar', {'usuarioId': 999, 'segredo': '0000'});
      }
      final r = await post('/api/entrar', {
        'usuarioId': a.trabalhador.id,
        'segredo': '1234',
      });
      expect(r.status, 401);
      final outroAparelho = await post('/api/entrar', {
        'usuarioId': a.trabalhador.id,
        'segredo': '1234',
      }, origem: '10.0.0.2');
      expect(outroAparelho.status, 200);
    });
    test(
      'chutar o PIN por semanas, trocando de aparelho, não adivinha',
      skip:
          'PROBLEMA C1: o bloqueio é sempre de 15 min e zera; com PIN de 4 '
          'números, quem troca de aparelho (IP) testa ~480 PINs por dia e '
          'acha qualquer PIN em até 21 dias. E qualquer um bloqueia o peão '
          'de propósito errando 5 vezes',
      () async {
        var tentativas = 0;
        for (var dia = 0; dia < 21; dia++) {
          for (var bloco = 0; bloco < 96; bloco++) {
            for (var i = 0; i < 5; i++) {
              tentativas++;
              await post('/api/entrar', {
                'usuarioId': a.trabalhador.id,
                'segredo': '9999',
              }, origem: 'ip-$tentativas');
            }
            a.agora = a.agora.add(const Duration(minutes: 15, seconds: 1));
          }
        }
        // Depois de ~10 mil tentativas, o sistema devia ter parado de vez.
        final r = await post('/api/entrar', {
          'usuarioId': a.trabalhador.id,
          'segredo': '1234',
        }, origem: 'ip-final');
        expect(r.status, 401);
      },
    );
  });

  group('sessão', () {
    test('sessão adulterada, cortada ou de outro usuário é recusada', () async {
      final s = await entrar(a.trabalhador.id!, '1234');
      final partes = s.split('.');
      final falsas = [
        '',
        'x',
        'a.b.c',
        '${a.admin.id}.${partes[1]}.${partes[2]}',
        '${partes[0]}.9999999999.${partes[2]}',
        '${partes[0]}.${partes[1]}.${partes[2]}x',
        '$s.extra',
        s.toUpperCase(),
      ];
      for (final f in falsas) {
        final r = await a.servidor.responder(
          PedidoCampo('GET', '/api/eu', sessao: f),
        );
        expect(r.status, 401, reason: 'sessão "$f"');
      }
    });
    test('sessão vencida (31 dias) é recusada', () async {
      final s = await entrar(a.trabalhador.id!, '1234');
      a.agora = a.agora.add(const Duration(days: 31));
      expect(await a.auth.usuarioDaSessao(s), isNull);
    });
    test('usuário desativado perde a sessão na hora', () async {
      final s = await entrar(a.trabalhador.id!, '1234');
      a.trabalhador.ativo = false;
      await a.campo.salvarUsuario(a.trabalhador);
      expect(await a.auth.usuarioDaSessao(s), isNull);
    });
    test(
      'trocar o PIN (celular roubado) derruba as sessões antigas',
      skip:
          'PROBLEMA C2: depois de trocar o PIN, a sessão antiga continua '
          'valendo até 30 dias; "Sair" só apaga o cookie daquele celular',
      () async {
        final s = await entrar(a.trabalhador.id!, '1234');
        await a.auth.trocarSegredo(a.trabalhador, '5678');
        expect(await a.auth.usuarioDaSessao(s), isNull);
      },
    );
    test('trabalhador não acessa a API do administrador', () async {
      final s = await entrar(a.trabalhador.id!, '1234');
      final r = await a.servidor.responder(
        PedidoCampo('GET', '/api/admin/lancamentos', sessao: s),
      );
      expect(r.status, anyOf(401, 403));
    });
  });

  group('JSON torto', () {
    late String s;
    setUp(() async => s = await entrar(a.trabalhador.id!, '1234'));

    final tortos = <String, String>{
      'vazio': '',
      'não é JSON': 'isto não é json',
      'lista': '[]',
      'número': '42',
      'null': 'null',
      'string': '"oi"',
      'cortado': '{"codigo": "abc',
      'itens não é lista': '{"itens": "x"}',
      'item não é objeto': '{"itens": [1, 2]}',
      'campos com tipo errado':
          '{"codigo": 1, "data": true, "operacaoId": "x", "talhaoIds": {}}',
      'profundo': '${'[' * 5000}${']' * 5000}',
    };
    tortos.forEach((nome, corpo) {
      test('$nome: 400 com frase, nunca 500', () async {
        final r = await post('/api/lancamentos', corpo, sessao: s);
        expect(r.status, 400, reason: '${r.json}');
      });
    });
    test('Content-Type errado: 415', () async {
      final r = await a.servidor.responder(
        PedidoCampo(
          'POST',
          '/api/lancamentos',
          corpo: jsonEncode(lanc()),
          sessao: s,
          tipoConteudo: 'text/plain',
        ),
      );
      expect(r.status, 415);
    });
  });

  group('valores do lançamento', () {
    late String s;
    setUp(() async => s = await entrar(a.trabalhador.id!, '1234'));

    Future<int> enviar(Map<String, Object?> corpo) async =>
        (await post('/api/lancamentos', corpo, sessao: s)).status;

    for (final q in [
      0,
      -1,
      '0',
      '-1,5',
      'abc',
      'NaN',
      'Infinity',
      '1e999',
      '',
    ]) {
      test('quantidade "$q" é recusada', () async {
        expect(await enviar(lanc(quantidade: q)), 400);
      });
    }
    for (final u in ['', 'l', 'litros', 'kg/ha', 'cc', null]) {
      test('medida "$u" é recusada', () async {
        expect(await enviar(lanc(unidade: u)), 400);
      });
    }
    for (final t in [0, -1, 'x']) {
      test('tanques "$t" é recusado', () async {
        expect(await enviar(lanc(tanques: t)), 400);
      });
    }
    for (final d in ['', 'ontem', '11/12/2026', '2026-13-01', null]) {
      test('data "$d" é recusada', () async {
        expect(await enviar(lanc(data: d)), 400);
      });
    }
    test('talhão repetido conta uma vez só', () async {
      expect(
        await enviar(lanc(talhoes: [a.dados.chico1.id, a.dados.chico1.id])),
        200,
      );
      final l = (await a.campo.listarLancamentos()).single;
      expect(l.talhaoIds, hasLength(1));
    });
    test('talhões vazios, inexistentes ou demais são recusados', () async {
      expect(await enviar(lanc(talhoes: [])), 400);
      expect(await enviar(lanc(talhoes: [999999])), 400);
      expect(await enviar(lanc(talhoes: List.filled(51, 1))), 400);
    });
    test(
      'observação de 256 letras é recusada; com HTML fica como texto',
      () async {
        expect(await enviar(lanc(obs: 'x' * 256)), 400);
        expect(await enviar(lanc(obs: '<img src=x onerror=alert(1)>')), 200);
      },
    );
    test(
      'data impossível (30/02) é recusada, não vira 02/03',
      skip:
          'PROBLEMA C3: DateTime.parse("2026-02-30") vira 02/03/2026 sem '
          'aviso; o lançamento entra num dia que ninguém digitou',
      () async {
        expect(await enviar(lanc(data: '2026-02-30')), 400);
      },
    );
    test(
      'data muito antiga (antes de 2020) é recusada',
      skip:
          'PROBLEMA C4: "0026-12-11" ou "1990-01-01" são aceitos (só o futuro '
          'é barrado)',
      () async {
        expect(await enviar(lanc(data: '0026-12-11')), 400);
      },
    );
    test(
      'quantidade maior que a coluna do banco (10 milhões) é recusada',
      skip:
          'PROBLEMA C5: 99999999 L passa na tela; no MySQL a coluna '
          'DECIMAL(10,3) recusa e vira "Erro de persistência" (500)',
      () async {
        expect(await enviar(lanc(quantidade: 99999999)), 400);
      },
    );
    test(
      'nome de produto fora do cadastro com mais de 80 letras é recusado',
      skip:
          'PROBLEMA C6: produtoOutro não tem limite; a coluna do banco é '
          'VARCHAR(80)',
      () async {
        final corpo = lanc();
        corpo['itens'] = [
          {'produtoOutro': 'P' * 120, 'quantidade': 1, 'unidade': 'L'},
        ];
        expect(await enviar(corpo), 400);
      },
    );
  });

  group('envio repetido e aprovação', () {
    test('o mesmo código 10 vezes grava um lançamento só', () async {
      final s = await entrar(a.trabalhador.id!, '1234');
      for (var i = 0; i < 10; i++) {
        expect((await post('/api/lancamentos', lanc(), sessao: s)).status, 200);
      }
      expect(await a.campo.listarLancamentos(), hasLength(1));
    });
    test(
      'código igual vindo de OUTRO usuário não devolve o lançamento alheio',
      skip:
          'PROBLEMA C7 (leve): quem manda um código já usado recebe de volta '
          'o lançamento de outra pessoa (id e situação)',
      () async {
        final s = await entrar(a.trabalhador.id!, '1234');
        await post('/api/lancamentos', lanc(), sessao: s);
        final outro = await a.auth.criarUsuario(
          nome: 'Outro',
          papel: PapelUsuario.trabalhador,
          segredo: '4321',
        );
        final s2 = await entrar(outro.id!, '4321');
        final r = await post('/api/lancamentos', lanc(), sessao: s2);
        expect(r.status, 400);
      },
    );
    test('aprovar duas vezes ao mesmo tempo cria UMA aplicação', () async {
      final l = await a.aprovacao.receber(a.lancamento());
      final r = await Future.wait([
        for (var i = 0; i < 5; i++)
          a.aprovacao
              .aprovar(l.id!, a.admin, taxaLitrosPorHa: 20)
              .then((_) => true, onError: (Object _) => false),
      ]);
      expect(r.where((x) => x), hasLength(1));
      expect(await a.repos.aplicacoes.listarTodos(), hasLength(1));
    });
    test('aprovar e recusar juntos: só uma decisão vale', () async {
      final l = await a.aprovacao.receber(a.lancamento());
      await Future.wait([
        a.aprovacao
            .aprovar(l.id!, a.admin, taxaLitrosPorHa: 20)
            .then((_) {}, onError: (Object _) {}),
        a.aprovacao
            .recusar(l.id!, a.admin, 'errado')
            .then((_) {}, onError: (Object _) {}),
      ]);
      final final_ = (await a.campo.buscarLancamento(l.id!))!;
      final aplicacoes = await a.repos.aplicacoes.listarTodos();
      if (final_.situacao == SituacaoLancamento.aprovado) {
        expect(aplicacoes, hasLength(1));
      } else {
        expect(aplicacoes, isEmpty);
      }
    });
    for (final taxa in ['0', '-5', 'abc', 'NaN', '', null]) {
      test(
        'aprovar com calda "$taxa" é recusado e continua pendente',
        () async {
          final l = await a.aprovacao.receber(a.lancamento());
          final s = await entrar(a.admin.id!, 'senha-forte');
          final r = await post('/api/admin/lancamentos/${l.id}/aprovar', {
            'taxa': taxa,
          }, sessao: s);
          expect(r.status, 400);
          expect((await a.campo.buscarLancamento(l.id!))!.pendente, isTrue);
        },
      );
    }
    test('aprovar lançamento que não existe: 400/404, nunca 500', () async {
      final s = await entrar(a.admin.id!, 'senha-forte');
      final r = await post(
        '/api/admin/lancamentos/99999999999999999999/aprovar',
        {'taxa': 20},
        sessao: s,
      );
      expect(r.status, anyOf(400, 404));
    });
    test('recusar sem motivo ou com 300 letras é recusado', () async {
      final l = await a.aprovacao.receber(a.lancamento());
      for (final m in ['', '   ', 'x' * 300]) {
        expect(
          () => a.aprovacao.recusar(l.id!, a.admin, m),
          throwsA(isA<AgroGestorException>()),
        );
      }
    });
  });
}
