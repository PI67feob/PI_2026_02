import 'dart:convert';

import 'package:caderno_fazenda/campo/campo_repository.dart';
import 'package:caderno_fazenda/campo/segredo.dart';
import 'package:caderno_fazenda/campo/usuario_campo.dart';
import 'package:caderno_fazenda/exceptions/agrogestor_exception.dart';
import 'package:caderno_fazenda/exceptions/dado_invalido_exception.dart';
import 'package:crypto/crypto.dart';

/// Falha ao entrar: PIN errado, usuário bloqueado ou desativado.
///
/// A mensagem já vem pronta para mostrar na tela do celular.
class AcessoNegadoException extends AgroGestorException {
  const AcessoNegadoException(super.mensagem);
}

/// Login do registro pelo celular: confere PIN ou senha, bloqueia quem erra
/// demais e emite a chave da sessão (guardada num cookie).
///
/// A chave da sessão é assinada com [chaveAssinatura] (HMAC-SHA256), então o
/// servidor não precisa guardar sessões: elas continuam valendo depois de um
/// reinício, enquanto a chave for a mesma. Desativar o usuário ou trocar o
/// PIN derruba a sessão na hora: cada pedido confere se ele ainda está ativo
/// e se a versão da sessão ainda é a atual.
class Autenticacao {
  final CampoRepository _repo;
  final List<int> _chave;
  final DateTime Function() _agora;

  /// Voltas do PBKDF2 nos hashes novos (os testes usam menos, para correr).
  final int voltas;

  /// Quantos erros seguidos bloqueiam o usuário.
  static const errosParaBloquear = 5;

  /// Duração do primeiro bloqueio; cada bloqueio seguido dura o dobro.
  static const tempoDeBloqueio = Duration(minutes: 15);

  /// Bloqueios seguidos a partir dos quais o administrador é avisado.
  static const bloqueiosParaAvisar = 3;

  /// Bloqueios seguidos que travam o usuário até o administrador trocar o
  /// PIN (são no máximo 25 chutes, de um milhão de PINs possíveis).
  static const bloqueiosParaTravar = 5;

  /// Quanto tempo o celular fica conectado sem pedir o PIN de novo.
  static const duracaoDaSessao = Duration(days: 30);

  /// Erros vindos do mesmo endereço (IP) dentro de [tempoDeBloqueio] que
  /// fazem o servidor parar de aceitar tentativas dele.
  static const errosPorEndereco = 20;

  final _errosPorOrigem = <String, List<DateTime>>{};

  Autenticacao(
    this._repo, {
    required String chaveAssinatura,
    DateTime Function()? agora,
    this.voltas = voltasPadrao,
  }) : _chave = utf8.encode(chaveAssinatura),
       _agora = agora ?? DateTime.now {
    if (chaveAssinatura.length < 16) {
      throw DadoInvalidoException(
        'CAMPO_CHAVE_SESSAO',
        'use pelo menos 16 letras',
      );
    }
  }

  /// Cria um usuário novo, guardando só o hash do segredo.
  ///
  /// Trabalhador usa PIN de 6 números; administrador usa senha com pelo
  /// menos 8 letras. Lança [DadoInvalidoException] se o segredo não servir ou
  /// se o nome já existir.
  Future<UsuarioCampo> criarUsuario({
    required String nome,
    required PapelUsuario papel,
    required String segredo,
  }) async {
    validarSegredo(papel, segredo);
    final existentes = await _repo.listarUsuarios();
    final normalizado = nome.trim().toLowerCase();
    if (existentes.any((u) => u.nome.toLowerCase() == normalizado)) {
      throw DadoInvalidoException('nome do usuário', 'já existe');
    }
    return _repo.salvarUsuario(
      UsuarioCampo(
        nome: nome,
        papel: papel,
        segredoHash: gerarHashSegredo(segredo, voltas: voltas),
      ),
    );
  }

  /// Troca o PIN ou a senha, tira o bloqueio e derruba todas as sessões
  /// abertas (celular roubado ou perdido).
  Future<void> trocarSegredo(UsuarioCampo usuario, String novo) async {
    validarSegredo(usuario.papel, novo);
    usuario
      ..segredoHash = gerarHashSegredo(novo, voltas: voltas)
      ..tentativasErradas = 0
      ..bloqueadoAte = null
      ..bloqueios = 0
      ..versaoSessao += 1;
    await _repo.salvarUsuario(usuario);
  }

  /// Derruba todas as sessões do usuário sem trocar o PIN.
  Future<void> encerrarSessoes(UsuarioCampo usuario) async {
    usuario.versaoSessao += 1;
    await _repo.salvarUsuario(usuario);
  }

  /// Usuários que precisam de atenção do administrador: travados ou com
  /// [bloqueiosParaAvisar] bloqueios seguidos (alguém pode estar chutando o
  /// PIN).
  Future<List<UsuarioCampo>> usuariosComAlerta() async {
    return [
      for (final u in await _repo.listarUsuarios())
        if (u.ativo && u.bloqueios >= bloqueiosParaAvisar) u,
    ];
  }

  /// `true` se o usuário está travado até o administrador trocar o PIN.
  static bool travado(UsuarioCampo u) => u.bloqueios >= bloqueiosParaTravar;

  /// Lança [DadoInvalidoException] se [segredo] não serve para o [papel].
  static void validarSegredo(PapelUsuario papel, String segredo) {
    if (papel == PapelUsuario.trabalhador) {
      if (!RegExp(r'^[0-9]{6}$').hasMatch(segredo)) {
        throw DadoInvalidoException('PIN', 'use 6 números');
      }
    } else if (segredo.length < 8) {
      throw DadoInvalidoException('senha', 'use pelo menos 8 letras');
    }
  }

  /// Confere o [segredo] do usuário [usuarioId] e devolve a chave da sessão.
  ///
  /// [origem] é o endereço de quem tenta (IP), para limitar as tentativas
  /// por aparelho. Lança [AcessoNegadoException] com mensagem para a tela.
  Future<String> entrar(
    int usuarioId,
    String segredo, {
    String origem = '',
  }) async {
    final agora = _agora();
    _limparErrosAntigos(origem, agora);
    if ((_errosPorOrigem[origem]?.length ?? 0) >= errosPorEndereco) {
      throw const AcessoNegadoException(
        'Muitas tentativas erradas deste aparelho. Espere 15 minutos.',
      );
    }

    final usuario = await _repo.buscarUsuario(usuarioId);
    if (usuario == null || !usuario.ativo) {
      _anotarErro(origem, agora);
      throw const AcessoNegadoException('Usuário ou PIN errado.');
    }
    if (travado(usuario)) {
      throw const AcessoNegadoException(
        'Acesso travado por muitos PINs errados. Peça ao administrador '
        'um PIN novo.',
      );
    }
    final bloqueio = usuario.bloqueadoAte;
    if (bloqueio != null && bloqueio.isAfter(agora)) {
      throw AcessoNegadoException(
        'Acesso bloqueado por errar o PIN $errosParaBloquear vezes. '
        'Tente de novo depois das ${_hora(bloqueio)}.',
      );
    }

    if (!conferirSegredo(segredo, usuario.segredoHash)) {
      _anotarErro(origem, agora);
      usuario.tentativasErradas++;
      if (usuario.tentativasErradas >= errosParaBloquear) {
        // Cada bloqueio seguido dura o dobro: 15 min, 30 min, 1 h, 2 h...
        final duracao = tempoDeBloqueio * (1 << usuario.bloqueios);
        usuario
          ..tentativasErradas = 0
          ..bloqueios += 1
          ..bloqueadoAte = agora.add(duracao);
      }
      await _repo.salvarUsuario(usuario);
      throw const AcessoNegadoException('Usuário ou PIN errado.');
    }

    if (usuario.tentativasErradas != 0 ||
        usuario.bloqueadoAte != null ||
        usuario.bloqueios != 0) {
      usuario
        ..tentativasErradas = 0
        ..bloqueadoAte = null
        ..bloqueios = 0;
      await _repo.salvarUsuario(usuario);
    }
    final expira = agora.add(duracaoDaSessao).millisecondsSinceEpoch ~/ 1000;
    final corpo = '${usuario.id}.${usuario.versaoSessao}.$expira';
    return '$corpo.${_assinar(corpo)}';
  }

  /// Devolve o usuário da [sessao], ou null se ela for inválida, tiver
  /// vencido ou o usuário tiver sido desativado.
  Future<UsuarioCampo?> usuarioDaSessao(String? sessao) async {
    if (sessao == null) {
      return null;
    }
    final partes = sessao.split('.');
    if (partes.length != 4) {
      return null;
    }
    final corpo = '${partes[0]}.${partes[1]}.${partes[2]}';
    if (!iguaisEmTempoConstante(
      utf8.encode(_assinar(corpo)),
      utf8.encode(partes[3]),
    )) {
      return null;
    }
    final id = int.tryParse(partes[0]);
    final versao = int.tryParse(partes[1]);
    final expira = int.tryParse(partes[2]);
    if (id == null || versao == null || expira == null) {
      return null;
    }
    if (_agora().millisecondsSinceEpoch ~/ 1000 > expira) {
      return null;
    }
    final usuario = await _repo.buscarUsuario(id);
    if (usuario == null || !usuario.ativo || usuario.versaoSessao != versao) {
      return null;
    }
    return usuario;
  }

  String _assinar(String corpo) {
    final mac = Hmac(sha256, _chave).convert(utf8.encode(corpo));
    return base64UrlEncode(mac.bytes).replaceAll('=', '');
  }

  void _anotarErro(String origem, DateTime agora) {
    (_errosPorOrigem[origem] ??= []).add(agora);
  }

  void _limparErrosAntigos(String origem, DateTime agora) {
    final lista = _errosPorOrigem[origem];
    if (lista == null) {
      return;
    }
    lista.removeWhere((t) => agora.difference(t) > tempoDeBloqueio);
    if (lista.isEmpty) {
      _errosPorOrigem.remove(origem);
    }
  }

  static String _hora(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';
}
