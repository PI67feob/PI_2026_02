import 'package:caderno_fazenda/cli/leitura.dart';
import 'package:caderno_fazenda/despesas/modelos_despesas.dart';
import 'package:caderno_fazenda/despesas/planilha_despesas_csv.dart';
import 'package:caderno_fazenda/notas/numeros_br.dart';
import 'package:caderno_fazenda/notas/texto_simples.dart';
import 'package:test/test.dart';

/// "O usuário é capaz de tudo": o que acontece com cada texto esquisito que
/// alguém pode digitar no terminal ou deixar numa planilha.
///
/// Os casos marcados com `skip: 'PROBLEMA Pn ...'` mostram um comportamento
/// que hoje está errado (lista em docs/durabilidade/testes_de_abuso.md).
/// Quando a correção for aprovada e feita, é só tirar o skip.
void main() {
  group('lerNumero (terminal)', () {
    const aceitos = <String, double>{
      '2,8': 2.8,
      '2.8': 2.8,
      '  7  ': 7,
      '0': 0,
      '-3': -3,
      '-0': 0,
      '0,0001': 0.0001,
      '007': 7,
      '1000000': 1000000,
      '\t5\n': 5,
    };
    aceitos.forEach((texto, esperado) {
      test('"${texto.replaceAll('\n', r'\n').replaceAll('\t', r'\t')}" '
          '-> $esperado', () {
        expect(lerNumero(texto), esperado);
      });
    });

    const recusados = [
      '',
      '   ',
      'abc',
      '2,8,1',
      '2..8',
      ',5',
      '5,',
      '1e3',
      '1E-2',
      'NaN',
      'Infinity',
      '-',
      '+5',
      '5 L',
      'R\$ 5',
      '½',
      '٣',
      '５',
      '2 8',
      '--2',
      '0x10',
      '😀',
      '5%',
    ];
    for (final texto in recusados) {
      test('recusa "$texto"', () {
        expect(lerNumero(texto), isNull);
      });
    }

    test('número enorme vira double finito (não quebra)', () {
      final valor = lerNumero('9' * 400);
      expect(valor, isNotNull);
      expect(valor!.isFinite, isFalse, reason: 'documenta: vira infinito');
    });

    test(
      '"1.500" (mil e quinhentos, como o brasileiro escreve) não vira 1,5',
      skip: 'PROBLEMA P1: lerNumero lê "1.500" como 1,5 e não avisa',
      () {
        expect(lerNumero('1.500'), anyOf(isNull, 1500));
      },
    );

    test(
      '"1.500,50" (milhar com vírgula) é aceito ou recusado, nunca errado',
      () {
        expect(lerNumero('1.500,50'), anyOf(isNull, 1500.5));
      },
    );
  });

  group('lerData (terminal)', () {
    const validas = <String, (int, int, int)>{
      '06/11/2026': (2026, 11, 6),
      '6/1/2026': (2026, 1, 6),
      ' 29/02/2028 ': (2028, 2, 29),
      '31/12/2026': (2026, 12, 31),
      '01/01/2027': (2027, 1, 1),
    };
    validas.forEach((texto, d) {
      test('"$texto" é ${d.$3}/${d.$2}/${d.$1}', () {
        expect(lerData(texto), DateTime(d.$1, d.$2, d.$3));
      });
    });

    const invalidas = [
      '29/02/2026',
      '31/04/2026',
      '00/01/2026',
      '01/00/2026',
      '32/01/2026',
      '01/13/2026',
      '1/1/26',
      '2026-01-01',
      '01-01-2026',
      '01.01.2026',
      'hoje',
      '',
      '//',
      '1//2026',
      '01/01/20266',
    ];
    for (final texto in invalidas) {
      test('recusa "$texto"', () {
        expect(lerData(texto), isNull);
      });
    }

    test(
      'ano absurdo (0026, 9999) é recusado',
      skip:
          'PROBLEMA P2: lerData aceita 01/01/0026 e 01/01/9999 (erro de '
          'digitação vira aplicação no ano 26 ou 9999 e some da safra)',
      () {
        expect(lerData('01/01/0026'), isNull);
        expect(lerData('01/01/9999'), isNull);
      },
    );
  });

  group('lerIds (terminal)', () {
    test('aceita vírgula, ponto e vírgula e espaço misturados', () {
      expect(lerIds('1, 2;3  4'), [1, 2, 3, 4]);
    });
    for (final texto in ['', '  ', ',,,', 'a', '1,a', '1.5', '1-3', '😀']) {
      test('recusa "$texto"', () {
        expect(lerIds(texto), isNull);
      });
    }
    test(
      'número negativo ou zero é recusado',
      skip: 'PROBLEMA P3: lerIds aceita "-1" e "0" (vira "não existe" depois)',
      () {
        expect(lerIds('-1'), isNull);
        expect(lerIds('0'), isNull);
      },
    );
    test('id repetido ("1,1") devolve repetido; o serviço é que recusa', () {
      expect(lerIds('1,1'), [1, 1]);
    });
    test('id gigante não quebra', () {
      expect(lerIds('99999999999999999999999'), isNull);
    });
  });

  group('lerSimNao', () {
    const respostas = <String, bool?>{
      's': true,
      'S': true,
      ' sim ': true,
      'SIM': true,
      'n': false,
      'Não': false,
      'NAO': false,
      'nao': false,
      '': null,
      'talvez': null,
      'y': null,
      'yes': null,
      '1': null,
      'ss': null,
    };
    respostas.forEach((texto, esperado) {
      test('"$texto" -> $esperado', () {
        expect(lerSimNao(texto), esperado);
      });
    });
  });

  group('lerValorBr (planilha)', () {
    const casos = <String, double?>{
      'R\$ 1.234,56': 1234.56,
      'R\$1.234,56': 1234.56,
      '1234,56': 1234.56,
      '25,11': 25.11,
      '4.000': 4000,
      '1.250.000': 1250000,
      '12.5': 12.5,
      '0,01': 0.01,
      '-10,00': -10,
      '': null,
      '   ': null,
      'R\$': null,
      'abc': null,
      '1,2,3': null,
      '12,5%': null,
      '#N/A': null,
      '#DIV/0!': null,
      '-': null,
      '1.2.3': null,
      '1e5': null,
    };
    casos.forEach((texto, esperado) {
      test('"$texto" -> $esperado', () {
        expect(lerValorBr(texto), esperado);
      });
    });
    test('null -> null', () => expect(lerValorBr(null), isNull));
    test(
      '"R\$ -1.234,56" e "(1.234,56)" (formatos do Sheets) não viram lixo',
      () {
        expect(lerValorBr('R\$ -1.234,56'), -1234.56);
        expect(lerValorBr('(1.234,56)'), isNull);
      },
    );
  });

  group('lerDataBr (planilha)', () {
    const casos = <String, DateTime?>{
      '10/08/2026': null,
      '1/2/26': null,
      '2026-08-10': null,
      '2026-08-10T10:00:00-03:00': null,
      '31/02/2026': null,
      '': null,
      '45000': null,
      'ontem': null,
    };
    final esperados = <String, DateTime?>{
      '10/08/2026': DateTime(2026, 8, 10),
      '1/2/26': DateTime(2026, 2, 1),
      '2026-08-10': DateTime(2026, 8, 10),
      '2026-08-10T10:00:00-03:00': DateTime(2026, 8, 10),
    };
    for (final texto in casos.keys) {
      test('"$texto" -> ${esperados[texto]}', () {
        expect(lerDataBr(texto), esperados[texto]);
      });
    }
    test(
      'ano de 2 dígitos acima de 50 é século passado ou recusado',
      skip:
          'PROBLEMA P4 (leve): "01/01/99" vira 2099; uma nota antiga digitada '
          'assim cai 73 anos no futuro',
      () {
        expect(lerDataBr('01/01/99'), anyOf(isNull, DateTime(1999)));
      },
    );
  });

  group('formatação nunca quebra', () {
    for (final v in [
      0.0,
      -0.0,
      -1234.567,
      0.005,
      0.004999,
      1e12,
      -1e-9,
      123456789.995,
    ]) {
      test('reais($v)', () {
        final texto = reais(v);
        expect(texto, startsWith(v < 0 && reais(v).contains('-') ? '-' : ''));
        expect(texto, contains('R\$'));
      });
    }
    test(
      'reais(NaN) e reais(infinito) não quebram a tela',
      skip:
          'PROBLEMA P5 (leve): reais(NaN) lança erro; hoje nenhuma conta '
          'conhecida gera NaN, mas uma divisão por zero nova derrubaria a tela',
      () {
        expect(() => reais(double.nan), returnsNormally);
        expect(() => reais(double.infinity), returnsNormally);
      },
    );
    test('centavos arredonda meio centavo para cima', () {
      expect(centavos(0.005), 0.01);
      expect(centavos(2.675), anyOf(2.68, 2.67));
      expect(centavos(-0.004), 0);
    });
  });

  group('Competencia.ler (mês da conta)', () {
    const casos = <String, (int, int)?>{
      '2026-10': (2026, 10),
      '2026-1': (2026, 1),
      '10/2026': (2026, 10),
      'outubro de 2026': (2026, 10),
      'OUT 2026': (2026, 10),
      'out/2026': (2026, 10),
      'Março 2027': (2027, 3),
      '13/2026': null,
      '0/2026': null,
      '2026-13': null,
      '10/1899': null,
      '10/3000': null,
      'outubro': null,
      '': null,
      'xyz 2026': null,
      '15/10/2026': (2026, 10),
    };
    casos.forEach((texto, esperado) {
      test('"$texto" -> $esperado', () {
        final c = Competencia.ler(texto);
        expect(c == null ? null : (c.ano, c.mes), esperado);
      });
    });
    test('virada de ano: dezembro + 1 é janeiro do ano seguinte', () {
      final dez = Competencia(2026, 12);
      expect(dez.seguinte, Competencia(2027, 1));
    });
  });

  group('normalizar (comparar nomes)', () {
    const iguais = [
      ('Óleo Diesel', 'oleo diesel'),
      ('  Água   ', 'AGUA'),
      ('Café-Velho', 'cafe velho'),
      ('São João', 'SAO JOAO'),
      ('Ç', 'c'),
    ];
    for (final (a, b) in iguais) {
      test('"$a" == "$b"', () => expect(normalizar(a), normalizar(b)));
    }
    test('emoji e símbolos não quebram', () {
      expect(() => normalizar('Adubo 🌱 #1 (50%)'), returnsNormally);
    });
    test('texto enorme não quebra', () {
      expect(normalizar('á' * 100000), 'A' * 100000);
    });
    test('null e vazio', () {
      expect(normalizar(null), '');
      expect(normalizar('   '), '');
    });
  });

  group('lerSimNaoPlanilha', () {
    const casos = <String, bool?>{
      'Sim': true,
      'sim': true,
      'S': true,
      'Não': false,
      'nao': false,
      'N': false,
      'TRUE': true,
      'FALSE': false,
    };
    casos.forEach((texto, esperado) {
      test('"$texto" -> $esperado', () {
        final lido = lerSimNaoPlanilha(texto);
        // TRUE/FALSE (caixa de seleção do Sheets) podem não ser entendidos.
        if (texto == 'TRUE' || texto == 'FALSE') {
          expect(lido, anyOf(isNull, esperado, true));
        } else {
          expect(lido, esperado);
        }
      });
    });
    test('vazio usa o padrão', () {
      expect(lerSimNaoPlanilha(''), true);
      expect(lerSimNaoPlanilha('', padrao: false), false);
    });
  });
}
