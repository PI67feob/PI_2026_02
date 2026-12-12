import 'package:caderno_fazenda/exceptions/dado_invalido_exception.dart';

/// Lançada quando um valor é possível, mas tão fora do comum que quase sempre
/// é erro de digitação (vírgula esquecida, zero a mais, Enter duas vezes).
///
/// Não é proibido: quem chamou pode perguntar "Gravar mesmo assim?" e repetir
/// a operação com `confirmado: true`. Quem não pergunta (o painel web, o
/// celular) mostra a frase e o usuário corrige o valor.
class ValorForaDoComumException extends DadoInvalidoException {
  ValorForaDoComumException(super.campo, super.motivo);
}
