import 'dart:async';
import 'dart:io';

import 'package:caderno_fazenda/exceptions/agrogestor_exception.dart';
import 'package:caderno_fazenda/exceptions/persistencia_exception.dart';
import 'package:caderno_fazenda/notas/compras_repository.dart';
import 'package:caderno_fazenda/notas/compras_repository_mysql.dart';
import 'package:caderno_fazenda/painel_web/servidor_painel.dart';
import 'package:caderno_fazenda/repositories/inicializador_banco.dart';

/// Abre o Painel Web Rural no navegador local com interface simples, botões
/// grandes, fluxo em 3 passos e as 4 abas de consulta (Estoque, Talhão/Safra,
/// Desperdício e Histórico), mais as compras e notas fiscais em `/compras/`.
///
/// Uso:
///   dart run bin/painel.dart             (dados em memória)
///   dart run bin/painel.dart --mysql     (tenta MySQL AWS; abre local se offline)
///   dart run bin/painel.dart --porta=8080
Future<void> main(List<String> argumentos) async {
  var porta = 8080;
  var arquivoCompras = arquivoPadraoDeCompras;
  for (final arg in argumentos) {
    if (arg.startsWith('--arquivo=')) {
      arquivoCompras = arg.substring('--arquivo='.length);
      continue;
    }
    if (arg == '--ajuda' || arg == '-h') {
      stdout.writeln(_ajuda);
      return;
    }
    if (arg.startsWith('--porta=')) {
      final lida = int.tryParse(arg.substring('--porta='.length));
      if (lida == null || lida < 1 || lida > 65535) {
        stderr.writeln('Porta inválida: $arg (use um número de 1 a 65535).');
        exitCode = 64;
        return;
      }
      porta = lida;
    } else if (arg != '--mysql' && arg != '--exigir-mysql') {
      stderr.writeln('Argumento desconhecido: $arg\n');
      stderr.writeln(_ajuda);
      exitCode = 64;
      return;
    }
  }

  final tentarMysql = argumentos.contains('--mysql');
  final exigirMysql = argumentos.contains('--exigir-mysql');
  ResultadoInicializacaoBanco? inicio;
  ServidorPainel? servidor;

  try {
    if (tentarMysql) {
      stdout.writeln('Verificando conexão com o MySQL na AWS...');
    }
    inicio = await inicializarRepositorios(
      tentarMysql: tentarMysql,
      exigirMysql: exigirMysql,
    );
    stdout.writeln(inicio.mensagemStatus);

    final compras = escolherRepositorioDeCompras(
      inicio.conexao,
      arquivo: arquivoCompras,
    );
    servidor = ServidorPainel(inicio, compras: compras);
    await servidor.iniciar(porta: porta);
    stdout.writeln('\nPainel Web Rural pronto em: ${servidor.url}');
    stdout.writeln('Compras e notas fiscais em: ${servidor.url}compras/');
    stdout.writeln('  (dados das compras: ${compras.origem})');
    stdout.writeln('Abra esse endereço no navegador.');
    stdout.writeln('Pressione Ctrl+C para encerrar.\n');

    final encerrar = Completer<void>();
    ProcessSignal.sigint.watch().listen((_) {
      if (!encerrar.isCompleted) {
        encerrar.complete();
      }
    });
    await encerrar.future;
  } on PersistenciaException catch (erro) {
    stderr.writeln('\nFALHOU: ${diagnosticarErroBanco(erro)}');
    stderr.writeln('Causa técnica: ${erro.causa}');
    exitCode = 1;
  } on AgroGestorException catch (erro) {
    stderr.writeln('\nFALHOU: ${diagnosticarErroBanco(erro)}');
    exitCode = 1;
  } finally {
    await servidor?.fechar();
    await inicio?.conexao?.fechar();
  }
}

const _ajuda = '''
Painel Web Rural do Caderno de Campo.

Uso:
  dart run bin/painel.dart              abre o painel em memória (porta 8080)
  dart run bin/painel.dart --mysql      tenta conectar na AWS (abre local se offline)
  dart run bin/painel.dart --porta=9000 escolhe outra porta
  dart run bin/painel.dart --arquivo=x.csv  outro arquivo de compras
                                        (padrão: dados/notas_fiscais.csv)
  dart run bin/painel.dart --ajuda      mostra esta mensagem''';
