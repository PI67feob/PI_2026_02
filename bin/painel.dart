import 'dart:io';

import 'package:caderno_fazenda/exceptions/persistencia_exception.dart';
import 'package:caderno_fazenda/notas/compras_repository.dart';
import 'package:caderno_fazenda/notas/compras_repository_mysql.dart';
import 'package:caderno_fazenda/notas/painel/servidor_painel.dart';
import 'package:caderno_fazenda/repositories/configuracao_banco.dart';
import 'package:caderno_fazenda/repositories/mysql/conexao_mysql.dart';

/// Painel de compras no navegador.
///
/// `dart run bin/painel.dart` abre um servidor só neste computador e mostra o
/// endereço (http://localhost:8080). Os dados são os mesmos do menu "Notas
/// fiscais e compras" do Caderno: o arquivo `dados/notas_fiscais.csv`, ou o
/// MySQL com `--mysql`.
Future<void> main(List<String> argumentos) async {
  if (argumentos.contains('--ajuda') || argumentos.contains('-h')) {
    stdout.writeln(_ajuda);
    return;
  }
  final porta = _valor(argumentos, '--porta');
  final arquivo = _valor(argumentos, '--arquivo') ?? arquivoPadraoDeCompras;
  ComprasRepository compras;
  ConexaoMysql? banco;
  if (argumentos.contains('--mysql')) {
    try {
      stdout.writeln('Conectando ao MySQL...');
      banco = await ConexaoMysql.abrir(ConfiguracaoBanco.doAmbiente());
      compras = ComprasRepositoryMysql(banco);
    } on PersistenciaException catch (erro) {
      stderr.writeln('FALHOU: ${erro.mensagem}\nCausa técnica: ${erro.causa}');
      exitCode = 1;
      return;
    }
  } else {
    compras = ComprasRepositoryArquivo(arquivo);
  }
  final servidor = await ServidorPainel(compras)
      .iniciar(porta: int.tryParse(porta ?? '') ?? 8080);
  final endereco = 'http://localhost:${servidor.port}';
  stdout.writeln('''

  Painel de compras aberto em:  $endereco

  Abra esse endereço no navegador (Chrome, Edge, Firefox).
  Dados em: ${compras.origem}
  Para fechar o painel, aperte Ctrl+C nesta janela.
''');
  ProcessSignal.sigint.watch().first.then((_) async {
    await servidor.close(force: true);
    await banco?.fechar();
    exit(0);
  });
}

String? _valor(List<String> argumentos, String nome) {
  for (final a in argumentos) {
    if (a.startsWith('$nome=')) {
      return a.substring(nome.length + 1);
    }
  }
  return null;
}

const _ajuda = '''
Painel de compras no navegador.

Uso:
  dart run bin/painel.dart                    dados em dados/notas_fiscais.csv
  dart run bin/painel.dart --mysql            dados no MySQL da AWS
  dart run bin/painel.dart --porta=8081       usa outra porta
  dart run bin/painel.dart --arquivo=x.csv    usa outro arquivo de compras''';
