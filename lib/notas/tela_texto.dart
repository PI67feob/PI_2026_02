/// Tabelas e gráficos de barras em texto puro, para o terminal.
///
/// Só usa caracteres simples (`#`, `-`, `|`), que aparecem certo em qualquer
/// terminal, inclusive o do Windows sem UTF-8.
library;

/// Corta [texto] em [largura] caracteres, terminando com "..." quando cortar.
String cortar(String texto, int largura) {
  if (texto.length <= largura) {
    return texto;
  }
  if (largura <= 3) {
    return texto.substring(0, largura);
  }
  return '${texto.substring(0, largura - 3)}...';
}

/// Monta uma tabela alinhada.
///
/// As colunas em [aDireita] (posições a partir de 0) ficam alinhadas pela
/// direita, para números e valores. [larguraMaxima] limita cada coluna (as
/// que não aparecerem lá não têm limite).
List<String> tabela(
  List<String> cabecalho,
  List<List<String>> linhas, {
  Set<int> aDireita = const {},
  Map<int, int> larguraMaxima = const {},
}) {
  final colunas = cabecalho.length;
  final larguras = List<int>.generate(colunas, (i) => cabecalho[i].length);
  for (final linha in linhas) {
    for (var i = 0; i < colunas && i < linha.length; i++) {
      if (linha[i].length > larguras[i]) {
        larguras[i] = linha[i].length;
      }
    }
  }
  for (final e in larguraMaxima.entries) {
    if (e.key < colunas && larguras[e.key] > e.value) {
      larguras[e.key] = e.value;
    }
  }
  String montar(List<String> linha) {
    final partes = <String>[];
    for (var i = 0; i < colunas; i++) {
      final texto = cortar(i < linha.length ? linha[i] : '', larguras[i]);
      partes.add(
        aDireita.contains(i)
            ? texto.padLeft(larguras[i])
            : texto.padRight(larguras[i]),
      );
    }
    return '  ${partes.join('  ')}'.trimRight();
  }

  return [
    montar(cabecalho),
    '  ${larguras.map((l) => '-' * l).join('  ')}',
    for (final linha in linhas) montar(linha),
  ];
}

/// Uma barra proporcional: `valor` de `maximo` em até [largura] `#`.
String barra(double valor, double maximo, [int largura = 24]) {
  if (maximo <= 0 || valor <= 0) {
    return '';
  }
  final tamanho = (valor / maximo * largura).round();
  return '#' * (tamanho < 1 ? 1 : tamanho);
}
