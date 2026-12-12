import 'package:caderno_fazenda/campo/segredo.dart';
import 'package:test/test.dart';

void main() {
  test('PBKDF2-HMAC-SHA256 bate com o vetor de teste da RFC 7914', () {
    final saida = pbkdf2Sha256('passwd'.codeUnits, 'salt'.codeUnits, 1, 64);
    final hex = saida.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    expect(
      hex,
      '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
      '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
    );
  });

  test('confere o PIN certo e recusa o errado', () {
    final hash = gerarHashSegredo('123456', voltas: 10);
    expect(hash, isNot(contains('123456')));
    expect(conferirSegredo('123456', hash), isTrue);
    expect(conferirSegredo('1235', hash), isFalse);
  });

  test('o mesmo PIN gera hashes diferentes (sal aleatório)', () {
    expect(
      gerarHashSegredo('123456', voltas: 10),
      isNot(gerarHashSegredo('123456', voltas: 10)),
    );
  });

  test('hash estragado não passa', () {
    expect(conferirSegredo('123456', 'qualquer coisa'), isFalse);
    expect(conferirSegredo('123456', r'pbkdf2-sha256$x$a$b'), isFalse);
  });
}
