import 'dart:io';

/// Guarda os erros técnicos num arquivo, para dar para descobrir depois o que
/// aconteceu (por exemplo, "o painel parou de gravar na terça à noite").
///
/// A tela mostra para o usuário só uma frase simples ("Erro de persistência:
/// salvar talhão"); o erro completo do MySQL vai para `logs/erros.log`, com a
/// data e a hora. Quando o arquivo passa de 1 MB ele vira `erros.log.1` e
/// começa um novo, então a pasta nunca cresce mais que uns 2 MB, mesmo
/// depois de anos de uso.
///
/// Nunca lança erro: se não conseguir escrever (disco cheio, pasta sem
/// permissão), escreve no terminal e segue.
class RegistroErros {
  RegistroErros._();

  /// Arquivo onde os erros são guardados. Fica fora do Git (`.gitignore`).
  /// Pode ser trocado pela variável de ambiente `CADERNO_LOG_ERROS`; com o
  /// valor `desligado`, nada é gravado em arquivo.
  static String caminho =
      Platform.environment['CADERNO_LOG_ERROS'] ?? 'logs/erros.log';

  /// Tamanho em que o arquivo é trocado por um novo.
  static int tamanhoMaximo = 1024 * 1024;

  /// Registra o erro de [onde] (o que o programa estava fazendo).
  static void registrar(String onde, Object erro, [StackTrace? pilha]) {
    final linha = StringBuffer()
      ..write(DateTime.now().toIso8601String())
      ..write(' | ')
      ..write(onde)
      ..write(' | ')
      ..write(erro.toString().replaceAll('\n', ' '));
    if (pilha != null) {
      final trecho = pilha.toString().split('\n').take(8).join('\n    ');
      linha.write('\n    $trecho');
    }
    linha.write('\n');

    if (caminho == 'desligado') {
      return;
    }
    try {
      final arquivo = File(caminho);
      arquivo.parent.createSync(recursive: true);
      if (arquivo.existsSync() && arquivo.lengthSync() > tamanhoMaximo) {
        arquivo.renameSync('$caminho.1');
      }
      File(
        caminho,
      ).writeAsStringSync(linha.toString(), mode: FileMode.append, flush: true);
    } catch (_) {
      try {
        stderr.write('[erro não gravado em $caminho] $linha');
      } catch (_) {
        // Sem terminal e sem disco não há onde avisar.
      }
    }
  }
}
