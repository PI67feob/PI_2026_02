import 'package:caderno_fazenda/campo/autenticacao.dart';
import 'package:caderno_fazenda/campo/usuario_campo.dart';
import 'package:caderno_fazenda/exceptions/dado_invalido_exception.dart';
import 'package:test/test.dart';

import 'ajuda_campo.dart';

void main() {
  late AmbienteCampo a;
  setUp(() async => a = await AmbienteCampo.criar());

  test('entra com o PIN certo e a sessão devolve o usuário', () async {
    final sessao = await a.auth.entrar(a.trabalhador.id!, '1234');
    final u = await a.auth.usuarioDaSessao(sessao);
    expect(u?.nome, 'Zé');
  });

  test('PIN errado é recusado com mensagem para a tela', () {
    expect(
      a.auth.entrar(a.trabalhador.id!, '9999'),
      throwsA(isA<AcessoNegadoException>()),
    );
  });

  test('bloqueia depois de 5 erros e libera depois de 15 minutos', () async {
    for (var i = 0; i < 5; i++) {
      await expectLater(
        a.auth.entrar(a.trabalhador.id!, '0000'),
        throwsA(isA<AcessoNegadoException>()),
      );
    }
    await expectLater(
      a.auth.entrar(a.trabalhador.id!, '1234'),
      throwsA(
        isA<AcessoNegadoException>().having(
          (e) => e.mensagem,
          'mensagem',
          contains('bloqueado'),
        ),
      ),
    );
    a.agora = a.agora.add(const Duration(minutes: 16));
    expect(await a.auth.entrar(a.trabalhador.id!, '1234'), isNotEmpty);
  });

  test('limita tentativas erradas do mesmo aparelho', () async {
    for (var i = 0; i < Autenticacao.errosPorEndereco; i++) {
      await expectLater(
        a.auth.entrar(999, '0000', origem: '10.0.0.9'),
        throwsA(isA<AcessoNegadoException>()),
      );
    }
    await expectLater(
      a.auth.entrar(a.trabalhador.id!, '1234', origem: '10.0.0.9'),
      throwsA(isA<AcessoNegadoException>()),
    );
    expect(
      await a.auth.entrar(a.trabalhador.id!, '1234', origem: '10.0.0.10'),
      isNotEmpty,
    );
  });

  test('sessão alterada, vencida ou de usuário desativado não vale', () async {
    final sessao = await a.auth.entrar(a.trabalhador.id!, '1234');
    final partes = sessao.split('.');
    final trocada = '${a.admin.id}.${partes[1]}.${partes[2]}';
    expect(await a.auth.usuarioDaSessao(trocada), isNull);
    expect(await a.auth.usuarioDaSessao('lixo'), isNull);

    a.trabalhador.ativo = false;
    await a.campo.salvarUsuario(a.trabalhador);
    expect(await a.auth.usuarioDaSessao(sessao), isNull);

    a.trabalhador.ativo = true;
    await a.campo.salvarUsuario(a.trabalhador);
    a.agora = a.agora.add(const Duration(days: 31));
    expect(await a.auth.usuarioDaSessao(sessao), isNull);
  });

  test('PIN precisa ter 4 a 6 números e senha 8 letras', () {
    expect(
      () => Autenticacao.validarSegredo(PapelUsuario.trabalhador, '12'),
      throwsA(isA<DadoInvalidoException>()),
    );
    expect(
      () => Autenticacao.validarSegredo(PapelUsuario.trabalhador, 'abcd'),
      throwsA(isA<DadoInvalidoException>()),
    );
    expect(
      () => Autenticacao.validarSegredo(PapelUsuario.administrador, 'curta'),
      throwsA(isA<DadoInvalidoException>()),
    );
  });

  test('não deixa criar dois usuários com o mesmo nome', () {
    expect(
      a.auth.criarUsuario(
        nome: 'zé',
        papel: PapelUsuario.trabalhador,
        segredo: '4321',
      ),
      throwsA(isA<DadoInvalidoException>()),
    );
  });
}
