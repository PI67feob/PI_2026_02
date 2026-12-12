import 'dart:io';

import 'package:caderno_fazenda/logs/registro_erros.dart';
import 'package:test/test.dart';

void main() {
  late Directory pasta;
  late String caminhoOriginal;
  late int tamanhoOriginal;

  setUp(() {
    pasta = Directory.systemTemp.createTempSync('registro_erros_');
    caminhoOriginal = RegistroErros.caminho;
    tamanhoOriginal = RegistroErros.tamanhoMaximo;
    RegistroErros.caminho = '${pasta.path}/logs/erros.log';
  });

  tearDown(() {
    RegistroErros.caminho = caminhoOriginal;
    RegistroErros.tamanhoMaximo = tamanhoOriginal;
    pasta.deleteSync(recursive: true);
  });

  test('grava a operação e o erro numa linha, criando a pasta', () {
    RegistroErros.registrar('salvar talhão', StateError('caiu\na rede'));
    final texto = File(RegistroErros.caminho).readAsStringSync();
    expect(texto, contains('| salvar talhão | Bad state: caiu a rede'));
  });

  test('quando passa do tamanho, guarda o antigo em .1 e começa outro', () {
    RegistroErros.tamanhoMaximo = 100;
    for (var i = 0; i < 5; i++) {
      RegistroErros.registrar('operação $i', 'x' * 60);
    }
    final atual = File(RegistroErros.caminho);
    final antigo = File('${RegistroErros.caminho}.1');
    expect(antigo.existsSync(), isTrue);
    expect(atual.lengthSync(), lessThan(300));
    expect(atual.readAsStringSync(), contains('operação 4'));
  });

  test('não lança erro quando não consegue escrever', () {
    RegistroErros.caminho = '/proc/nao-da-para-escrever/erros.log';
    expect(() => RegistroErros.registrar('teste', 'erro'), returnsNormally);
  });
}
