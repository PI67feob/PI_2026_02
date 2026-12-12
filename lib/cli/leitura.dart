/// Funções que transformam o que o usuário digitou em número, data e lista.
///
/// Todas devolvem null quando o texto não faz sentido, para o menu perguntar
/// de novo em vez de quebrar.
library;

final RegExp _padraoNumero = RegExp(r'^-?\d+([.,]\d+)?$');
final RegExp _padraoMilhar = RegExp(r'^-?[1-9]\d{0,2}(\.\d{3})+(,\d+)?$');
final RegExp _padraoData = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$');

/// Anos aceitos numa data digitada. Fora disso é erro de digitação
/// (`01/01/0026`, `01/01/9999`) e a pergunta é feita de novo.
const int anoMinimoDigitado = 1900;
const int anoMaximoDigitado = 2100;
final RegExp _padraoSeparador = RegExp(r'[\s,;]+');

/// Lê um número escrito com vírgula ou ponto decimal: `2,8` e `2.8` dão 2.8.
///
/// Ponto seguido de grupos de exatamente três dígitos é milhar, como o
/// brasileiro escreve e como a planilha lê: `1.500` é mil e quinhentos e
/// `1.500,5` é mil e quinhentos e meio. `0.500` continua meio (não começa
/// com milhar) e `2.8`, `1.25` continuam decimais.
///
/// Aceita o sinal de menos (as funções de cálculo sabem recusar valores
/// negativos). Não aceita letras, texto vazio nem número que não cabe num
/// double.
double? lerNumero(String texto) {
  var limpo = texto.trim();
  if (_padraoMilhar.hasMatch(limpo)) {
    limpo = limpo.replaceAll('.', '');
  } else if (!_padraoNumero.hasMatch(limpo)) {
    return null;
  }
  final valor = double.parse(limpo.replaceAll(',', '.'));
  return valor.isFinite ? valor : null;
}

/// Lê uma data escrita como dia/mês/ano (`06/11/2026`).
///
/// Devolve null se o texto estiver em outro formato, se a data não existir
/// (`31/02/2026`) ou se o ano for absurdo (antes de 1900 ou depois de 2100).
DateTime? lerData(String texto) {
  final partes = _padraoData.firstMatch(texto.trim());
  if (partes == null) {
    return null;
  }
  final dia = int.parse(partes.group(1)!);
  final mes = int.parse(partes.group(2)!);
  final ano = int.parse(partes.group(3)!);
  if (ano < anoMinimoDigitado || ano > anoMaximoDigitado) {
    return null;
  }
  final data = DateTime(ano, mes, dia);
  // O DateTime "corrige" datas impossíveis (31/02 vira 03/03): se o dia ou o
  // mês mudou, a data digitada não existe.
  if (data.day != dia || data.month != mes || data.year != ano) {
    return null;
  }
  return data;
}

/// Lê uma lista de números inteiros separados por vírgula, ponto e vírgula ou
/// espaço: `1,2` e `1 2` dão [1, 2]. Devolve null se algum item não for um
/// inteiro maior que zero (os números da lista são sempre a partir de 1) ou
/// se a lista estiver vazia.
List<int>? lerIds(String texto) {
  final partes = texto
      .split(_padraoSeparador)
      .where((parte) => parte.isNotEmpty)
      .toList();
  if (partes.isEmpty) {
    return null;
  }
  final ids = <int>[];
  for (final parte in partes) {
    final id = int.tryParse(parte);
    if (id == null || id <= 0) {
      return null;
    }
    ids.add(id);
  }
  return ids;
}

/// Lê uma resposta de sim ou não: `s` e `sim` dão true; `n`, `nao` e `não`
/// dão false. Devolve null para qualquer outra coisa.
bool? lerSimNao(String texto) {
  switch (texto.trim().toLowerCase()) {
    case 's':
    case 'sim':
      return true;
    case 'n':
    case 'nao':
    case 'não':
      return false;
    default:
      return null;
  }
}
