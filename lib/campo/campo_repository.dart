import 'package:caderno_fazenda/campo/lancamento_campo.dart';
import 'package:caderno_fazenda/campo/usuario_campo.dart';
import 'package:caderno_fazenda/exceptions/registro_nao_encontrado_exception.dart';

/// Onde ficam os usuários e os lançamentos do registro pelo celular.
///
/// Há duas versões: [CampoRepositoryMemoria] (testes e uso sem banco) e
/// `CampoRepositoryMysql` (tabelas de `banco/lancamentos_campo.sql`).
abstract interface class CampoRepository {
  /// De onde vêm os dados, para mostrar ao usuário.
  String get origem;

  /// Grava o usuário (insere sem id, atualiza com id) e o devolve com id.
  Future<UsuarioCampo> salvarUsuario(UsuarioCampo usuario);

  /// Usuário de [id], ou null.
  Future<UsuarioCampo?> buscarUsuario(int id);

  /// Todos os usuários, em ordem de nome.
  Future<List<UsuarioCampo>> listarUsuarios();

  /// Grava um lançamento novo e o devolve com id.
  ///
  /// Se já existir um lançamento com o mesmo `codigo` (envio repetido pelo
  /// celular), não grava de novo: devolve o que já estava gravado.
  Future<LancamentoCampo> inserirLancamento(LancamentoCampo lancamento);

  /// Lançamento de [id], ou null.
  Future<LancamentoCampo?> buscarLancamento(int id);

  /// Lançamentos, do mais novo para o mais antigo, filtrados por
  /// [situacao] e por [usuarioId] quando informados.
  Future<List<LancamentoCampo>> listarLancamentos({
    SituacaoLancamento? situacao,
    int? usuarioId,
    int limite = 200,
  });

  /// Grava a decisão do administrador (situação, motivo, quem, quando e a
  /// aplicação criada). Lança [RegistroNaoEncontradoException].
  Future<void> salvarDecisao(LancamentoCampo lancamento);
}

/// Versão em memória: some quando o programa termina.
class CampoRepositoryMemoria implements CampoRepository {
  final _usuarios = <int, UsuarioCampo>{};
  final _lancamentos = <int, LancamentoCampo>{};
  var _proximoUsuario = 1;
  var _proximoLancamento = 1;

  @override
  String get origem => 'memória (some ao fechar)';

  @override
  Future<UsuarioCampo> salvarUsuario(UsuarioCampo usuario) async {
    if (usuario.id == null) {
      usuario.definirId(_proximoUsuario++);
    }
    _usuarios[usuario.id!] = usuario;
    return usuario;
  }

  @override
  Future<UsuarioCampo?> buscarUsuario(int id) async => _usuarios[id];

  @override
  Future<List<UsuarioCampo>> listarUsuarios() async {
    return _usuarios.values.toList()
      ..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  }

  @override
  Future<LancamentoCampo> inserirLancamento(LancamentoCampo lancamento) async {
    for (final existente in _lancamentos.values) {
      if (existente.codigo == lancamento.codigo) {
        return existente;
      }
    }
    lancamento.definirId(_proximoLancamento++);
    _lancamentos[lancamento.id!] = lancamento;
    return lancamento;
  }

  @override
  Future<LancamentoCampo?> buscarLancamento(int id) async => _lancamentos[id];

  @override
  Future<List<LancamentoCampo>> listarLancamentos({
    SituacaoLancamento? situacao,
    int? usuarioId,
    int limite = 200,
  }) async {
    final lista = [
      for (final l in _lancamentos.values)
        if ((situacao == null || l.situacao == situacao) &&
            (usuarioId == null || l.usuarioId == usuarioId))
          l,
    ]..sort((a, b) => b.id!.compareTo(a.id!));
    return lista.take(limite).toList();
  }

  @override
  Future<void> salvarDecisao(LancamentoCampo lancamento) async {
    final id = lancamento.id;
    if (id == null || !_lancamentos.containsKey(id)) {
      throw RegistroNaoEncontradoException('lançamento', id ?? 0);
    }
    _lancamentos[id] = lancamento;
  }
}
