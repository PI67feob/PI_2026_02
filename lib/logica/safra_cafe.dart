import 'package:caderno_fazenda/exceptions/dado_invalido_exception.dart';

/// Mês em que começa o ciclo da safra cafeeira no Brasil (julho = 7).
///
/// De julho de um ano a junho do ano seguinte (ex.: 01/07/2025 a 30/06/2026
/// forma a safra `2025/2026`).
const int mesInicioSafraPadrao = 7;

/// Devolve o rótulo da safra cafeeira para uma [data].
///
/// Com [mesInicio] = `7` (padrão), datas de `01/07/2025` a `30/06/2026`
/// retornam `'2025/2026'`, e datas a partir de `01/07/2026` retornam
/// `'2026/2027'`. Quando [mesInicio] é `1`, retorna apenas o ano civil
/// (`'2026'`).
///
/// Lança [DadoInvalidoException] se [mesInicio] não estiver entre `1` e `12`.
String safraDeCafe(DateTime data, {int mesInicio = mesInicioSafraPadrao}) {
  if (mesInicio < 1 || mesInicio > 12) {
    throw DadoInvalidoException(
      'mês de início da safra',
      'use um número de 1 a 12',
    );
  }
  if (mesInicio == 1) {
    return '${data.year}';
  }
  final anoInicio = data.month >= mesInicio ? data.year : data.year - 1;
  return '$anoInicio/${anoInicio + 1}';
}

/// Converte um rótulo de [safra] (ex.: `'2025/2026'` ou `'2026'`) no intervalo
/// de datas correspondente, inclusive nos dois extremos.
///
/// Devolve `null` se o texto não estiver em um formato válido ou se os anos
/// em `'AAAA/BBBB'` não forem consecutivos.
({DateTime inicio, DateTime fim})? periodoDaSafra(
  String safra, {
  int mesInicio = mesInicioSafraPadrao,
}) {
  if (mesInicio < 1 || mesInicio > 12) {
    return null;
  }
  final limpo = safra.trim();
  final doisAnos = RegExp(r'^(\d{4})/(\d{4})$').firstMatch(limpo);
  if (doisAnos != null) {
    final ano1 = int.parse(doisAnos.group(1)!);
    final ano2 = int.parse(doisAnos.group(2)!);
    if (ano2 != ano1 + 1 || mesInicio == 1) {
      return null;
    }
    final inicio = DateTime(ano1, mesInicio, 1);
    final fim = DateTime(ano2, mesInicio, 0);
    return (inicio: inicio, fim: fim);
  }
  final umAno = RegExp(r'^(\d{4})$').firstMatch(limpo);
  if (umAno != null && mesInicio == 1) {
    final ano = int.parse(umAno.group(1)!);
    return (inicio: DateTime(ano, 1, 1), fim: DateTime(ano, 12, 31));
  }
  return null;
}
