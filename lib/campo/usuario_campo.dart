import 'package:caderno_fazenda/exceptions/dado_invalido_exception.dart';
import 'package:caderno_fazenda/models/entidade.dart';
import 'package:caderno_fazenda/models/validacoes.dart';

/// O que a pessoa pode fazer no registro pelo celular.
enum PapelUsuario {
  /// Envia lançamentos de aplicação e vê só os próprios. Entra com PIN.
  trabalhador('trabalhador'),

  /// Vê a fila, corrige, aprova e recusa. Entra com senha.
  administrador('administrador');

  /// Texto gravado no banco (coluna `papel`).
  final String codigo;

  const PapelUsuario(this.codigo);

  /// Converte o texto do banco no papel. Lança [DadoInvalidoException].
  static PapelUsuario deCodigo(String codigo) {
    for (final papel in values) {
      if (papel.codigo == codigo.trim().toLowerCase()) {
        return papel;
      }
    }
    throw DadoInvalidoException('papel', 'use trabalhador ou administrador');
  }
}

/// Uma pessoa que usa o registro pelo celular (tabela `usuario_campo`).
///
/// O PIN ou a senha nunca ficam guardados: só o [segredoHash], feito por
/// `gerarHashSegredo`. As tentativas erradas e o bloqueio ficam aqui para
/// sobreviver a um reinício do servidor.
class UsuarioCampo extends Entidade {
  late String _nome;

  /// Trabalhador ou administrador.
  PapelUsuario papel;

  /// Hash do PIN (trabalhador) ou da senha (administrador).
  String segredoHash;

  /// `false` desliga o acesso na hora (celular perdido, saiu da fazenda).
  bool ativo;

  /// Quantas vezes seguidas errou o PIN ou a senha.
  int tentativasErradas;

  /// Até quando o acesso fica bloqueado depois de errar demais.
  DateTime? bloqueadoAte;

  /// Cria o usuário. Lança [DadoInvalidoException] se o nome estiver vazio.
  UsuarioCampo({
    required String nome,
    required this.papel,
    required this.segredoHash,
    this.ativo = true,
    this.tentativasErradas = 0,
    this.bloqueadoAte,
    super.id,
  }) {
    this.nome = nome;
  }

  /// Nome que aparece na lista do celular (ex.: "Zé da bomba").
  String get nome => _nome;

  set nome(String valor) {
    _nome = textoObrigatorio(valor, 'nome do usuário');
  }

  /// `true` para administrador.
  bool get administrador => papel == PapelUsuario.administrador;
}
