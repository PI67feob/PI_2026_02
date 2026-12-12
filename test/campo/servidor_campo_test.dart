import 'dart:convert';
import 'dart:io';

import 'package:caderno_fazenda/campo/servidor_campo.dart';
import 'package:test/test.dart';

import 'ajuda_campo.dart';

void main() {
  late AmbienteCampo a;
  setUp(() async => a = await AmbienteCampo.criar());

  Future<String> entrar(int id, String segredo) async {
    final r = await a.servidor.responder(
      PedidoCampo(
        'POST',
        '/api/entrar',
        corpo: jsonEncode({'usuarioId': id, 'segredo': segredo}),
      ),
    );
    expect(r.status, 200);
    return r.novaSessao!;
  }

  Map<String, Object?> lancamentoJson({String codigo = 'codigo-api-0001'}) => {
    'codigo': codigo,
    'data': '2026-12-11',
    'operacaoId': a.dados.operacao.id,
    'aplicadorId': a.dados.drone.id,
    'talhaoIds': [a.dados.chico1.id],
    'itens': [
      {'insumoId': a.dados.orkestra.id, 'quantidade': '1,5', 'unidade': 'L'},
    ],
    'tanques': null,
    'horasAteChuva': null,
    'observacao': '<script>alert(1)</script>',
  };

  test(
    'serve a tela do celular, a de aprovações, o CSS e os scripts',
    () async {
      final celular = await a.servidor.responder(const PedidoCampo('GET', '/'));
      expect(celular.texto, contains('id="form-aplicacao"'));
      expect(celular.texto, contains('href="campo.css"'));
      final admin = await a.servidor.responder(
        const PedidoCampo('GET', '/aprovacoes'),
      );
      expect(admin.texto, contains('id="lista"'));
      for (final caminho in ['/campo.css', '/celular.js', '/aprovacoes.js']) {
        final r = await a.servidor.responder(PedidoCampo('GET', caminho));
        expect(r.status, 200, reason: caminho);
      }
    },
  );

  test('sem sessão, a API pede para entrar', () async {
    final r = await a.servidor.responder(
      const PedidoCampo('GET', '/api/cadastro'),
    );
    expect(r.status, 401);
  });

  test(
    'POST precisa ser JSON (proteção contra formulário de outro site)',
    () async {
      final sessao = await entrar(a.trabalhador.id!, '123456');
      final r = await a.servidor.responder(
        PedidoCampo(
          'POST',
          '/api/lancamentos',
          sessao: sessao,
          corpo: 'codigo=x',
          tipoConteudo: 'application/x-www-form-urlencoded',
        ),
      );
      expect(r.status, 415);
    },
  );

  test('trabalhador envia e vê o próprio lançamento pendente', () async {
    final sessao = await entrar(a.trabalhador.id!, '123456');
    final r = await a.servidor.responder(
      PedidoCampo(
        'POST',
        '/api/lancamentos',
        sessao: sessao,
        corpo: jsonEncode(lancamentoJson()),
      ),
    );
    expect(r.status, 200, reason: '${r.json}');
    expect((r.json as Map)['situacao'], 'pendente');

    final meus = await a.servidor.responder(
      PedidoCampo('GET', '/api/lancamentos/meus', sessao: sessao),
    );
    expect(meus.json, hasLength(1));
    expect(await a.repos.aplicacoes.listarTodos(), isEmpty);
  });

  test('dado errado volta 400 com mensagem', () async {
    final sessao = await entrar(a.trabalhador.id!, '123456');
    final r = await a.servidor.responder(
      PedidoCampo(
        'POST',
        '/api/lancamentos',
        sessao: sessao,
        corpo: jsonEncode({...lancamentoJson(), 'talhaoIds': <int>[]}),
      ),
    );
    expect(r.status, 400);
    expect((r.json as Map)['erro'], contains('talhão'));
  });

  test('trabalhador não acessa a fila do administrador', () async {
    final sessao = await entrar(a.trabalhador.id!, '123456');
    final r = await a.servidor.responder(
      PedidoCampo('GET', '/api/admin/lancamentos', sessao: sessao),
    );
    expect(r.status, 403);
  });

  test('administrador vê a fila, aprova e recusa', () async {
    final trab = await entrar(a.trabalhador.id!, '123456');
    for (final codigo in ['codigo-api-0001', 'codigo-api-0002']) {
      await a.servidor.responder(
        PedidoCampo(
          'POST',
          '/api/lancamentos',
          sessao: trab,
          corpo: jsonEncode(lancamentoJson(codigo: codigo)),
        ),
      );
    }
    final admin = await entrar(a.admin.id!, 'senha-forte');
    final fila = await a.servidor.responder(
      PedidoCampo('GET', '/api/admin/lancamentos', sessao: admin),
    );
    final lista = fila.json as List;
    expect(lista, hasLength(2));
    expect((lista.first as Map)['autor'], 'Zé');

    final aprovar = await a.servidor.responder(
      PedidoCampo(
        'POST',
        '/api/admin/lancamentos/1/aprovar',
        sessao: admin,
        corpo: jsonEncode({'taxa': '120'}),
      ),
    );
    expect(aprovar.status, 200, reason: '${aprovar.json}');
    expect((aprovar.json as Map)['aplicacaoId'], isNotNull);

    final recusar = await a.servidor.responder(
      PedidoCampo(
        'POST',
        '/api/admin/lancamentos/2/recusar',
        sessao: admin,
        corpo: jsonEncode({'motivo': 'repetido'}),
      ),
    );
    expect(recusar.status, 200);
    expect(await a.repos.aplicacoes.listarTodos(), hasLength(1));
  });

  test(
    'pelo HTTP de verdade: cookie seguro e cabeçalhos de proteção',
    () async {
      await a.servidor.iniciar(porta: 0);
      addTearDown(a.servidor.fechar);
      final cliente = HttpClient();
      addTearDown(cliente.close);
      final base = 'http://127.0.0.1:${a.servidor.porta}';

      final pagina = await (await cliente.getUrl(Uri.parse('$base/'))).close();
      await pagina.drain<void>();
      expect(
        pagina.headers.value('content-security-policy'),
        contains("'self'"),
      );
      expect(pagina.headers.value('x-frame-options'), 'DENY');

      final req = await cliente.postUrl(Uri.parse('$base/api/entrar'));
      req.headers.contentType = ContentType.json;
      req.write(
        jsonEncode({'usuarioId': a.trabalhador.id, 'segredo': '123456'}),
      );
      final res = await req.close();
      await res.drain<void>();
      final cookie = res.headers[HttpHeaders.setCookieHeader]!.single;
      expect(cookie, contains('HttpOnly'));
      expect(cookie, contains('SameSite=Strict'));

      final outroSite = await cliente.postUrl(Uri.parse('$base/api/sair'));
      outroSite.headers
        ..contentType = ContentType.json
        ..set('origin', 'https://site-mau.example');
      outroSite.write('{}');
      final bloqueado = await outroSite.close();
      await bloqueado.drain<void>();
      expect(bloqueado.statusCode, 403);
    },
  );
}
