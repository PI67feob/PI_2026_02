import 'dart:io';

import 'package:caderno_fazenda/cli/interacao.dart';
import 'package:caderno_fazenda/cli/menu_notas.dart';
import 'package:caderno_fazenda/cli/terminal.dart';
import 'package:caderno_fazenda/notas/compras_repository.dart';

/// Abre direto o menu "Notas fiscais e compras", sem passar pelo Caderno.
///
/// `dart run bin/notas.dart` usa o arquivo `dados/notas_fiscais.csv`.
/// Para o MySQL e para ligar as compras ao cadastro de insumos, use o menu
/// completo: `dart run bin/caderno.dart --mysql`.
Future<void> main(List<String> argumentos) async {
  final arquivo = argumentos.isEmpty
      ? arquivoPadraoDeCompras
      : argumentos.first;
  final ui = Interacao(const TerminalConsole(), pausas: stdin.hasTerminal);
  try {
    await MenuNotas(ui, ComprasRepositoryArquivo(arquivo)).executar();
    ui.linha('\nAté logo!\n');
  } on EntradaEncerrada {
    ui.linha('\n\nA entrada de texto acabou. Até logo!\n');
  }
}
