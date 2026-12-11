import 'dart:async';
import 'dart:io';

import 'package:caderno_fazenda/exceptions/agrogestor_exception.dart';
import 'package:caderno_fazenda/exceptions/persistencia_exception.dart';
import 'package:caderno_fazenda/repositories/configuracao_banco.dart';
import 'package:mysql_client_plus/mysql_client_plus.dart';

/// Conexão com o MySQL (AWS RDS) compartilhada pelos repositórios MySQL.
///
/// Abre a conexão com TLS por padrão, conferindo o certificado do servidor
/// contra o `global-bundle.pem` (a lista pública de certificados da AWS). Os
/// dados de acesso vêm de [ConfiguracaoBanco], que lê variáveis de ambiente ou
/// um arquivo `.env` fora do Git: nenhuma senha fica escrita no código.
///
/// Todo erro do driver vira [PersistenciaException]. O erro técnico original
/// fica em `causa`, para depuração, e não aparece na mensagem.
class ConexaoMysql {
  final MySQLConnection _conexao;

  ConexaoMysql._(this._conexao);

  /// Caminho padrão do certificado, relativo à pasta de onde o programa roda
  /// (a raiz do projeto, com `dart run`).
  static const certificadoPadrao = 'global-bundle.pem';

  /// Abre a conexão com o banco descrito em [config].
  ///
  /// Quando `config.usarTls` é verdadeiro, exige o arquivo de [certificado]
  /// (ou `config.certificadoTls`). Lança [PersistenciaException] se o arquivo
  /// não existir, se o servidor não responder dentro do tempo limite (AWS RDS
  /// desconectado ou IP não liberado) ou se o usuário/senha forem recusados.
  static Future<ConexaoMysql> abrir(
    ConfiguracaoBanco config, {
    String? certificado,
    Duration? timeout,
  }) async {
    final prazo = timeout ?? config.timeoutConexao;
    final caminhoCertificado = certificado ?? config.certificadoTls;
    MySQLConnection? conexaoPendente;

    try {
      SecurityContext? contexto;
      if (config.usarTls) {
        final arquivoCert = File(caminhoCertificado);
        if (!arquivoCert.existsSync()) {
          throw PersistenciaException(
            'conectar ao banco',
            causa:
                'Certificado TLS "$caminhoCertificado" não encontrado na raiz '
                'do projeto.',
          );
        }
        contexto = SecurityContext()
          ..setTrustedCertificates(caminhoCertificado);
      }

      final conexao = await MySQLConnection.createConnection(
        host: config.host,
        port: config.porta,
        userName: config.usuario,
        password: config.senha,
        databaseName: config.nomeBanco,
        secure: config.usarTls,
        securityContext: contexto,
      ).timeout(prazo);

      conexaoPendente = conexao;
      await conexao.connect().timeout(prazo);
      return ConexaoMysql._(conexao);
    } on PersistenciaException {
      await _fecharSilencioso(conexaoPendente);
      rethrow;
    } catch (erro) {
      await _fecharSilencioso(conexaoPendente);
      throw PersistenciaException('conectar ao banco', causa: erro);
    }
  }

  /// Verifica rapidamente se a conexão com o servidor ainda responde.
  Future<bool> testar({Duration timeout = const Duration(seconds: 4)}) async {
    try {
      await _conexao.execute('SELECT 1').timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Roda [acao] com a conexão aberta e traduz os erros do driver.
  ///
  /// [operacao] diz o que estava sendo feito (ex.: `salvar área`) e vai para a
  /// mensagem da [PersistenciaException]. Exceções do próprio projeto
  /// ([AgroGestorException], como `RegistroNaoEncontradoException`) passam
  /// sem alteração.
  Future<T> usar<T>(
    String operacao,
    Future<T> Function(MySQLConnection conexao) acao,
  ) async {
    try {
      return await acao(_conexao);
    } on AgroGestorException {
      rethrow;
    } catch (erro) {
      throw PersistenciaException(operacao, causa: erro);
    }
  }

  /// Fecha a conexão. Chame ao terminar o programa.
  Future<void> fechar() async {
    try {
      await _conexao.close();
    } catch (erro) {
      throw PersistenciaException('fechar a conexão', causa: erro);
    }
  }

  static Future<void> _fecharSilencioso(MySQLConnection? conexao) async {
    if (conexao == null) {
      return;
    }
    try {
      await conexao.close();
    } catch (_) {
      // Ignora falha ao fechar conexão parcialmente aberta.
    }
  }
}
