import 'dart:io';

import 'package:caderno_fazenda/despesas/planilha_despesas_csv.dart';
import 'package:caderno_fazenda/folha/planilha_folha_csv.dart';
import 'package:caderno_fazenda/notas/nfe_xml.dart';
import 'package:caderno_fazenda/notas/numeros_br.dart';
import 'package:caderno_fazenda/notas/planilha_csv.dart';
import 'package:test/test.dart';

/// Arquivos estragados, editados à mão, cortados no meio ou maliciosos.
///
/// Regra: o programa avisa com uma frase (FormatException ou
/// NotaInvalidaException, que o menu mostra) ou lê o que der, com aviso.
/// Nunca outro tipo de erro, nunca trava e nunca some com linhas sem avisar.
void main() {
  final planilhaBoa = File('test/notas/arquivos/planilha_exemplo.csv')
      .readAsStringSync();
  final xmlBom = File('test/notas/arquivos/nota_exemplo.xml')
      .readAsStringSync();
  final cabecalho = cabecalhoDaPlanilha.join(',');

  Matcher soErroComFrase() => anyOf(
    returnsNormally,
    throwsA(anyOf(isA<FormatException>(), isA<NotaInvalidaException>())),
  );

  group('lerCsv', () {
    const casos = <String, String>{
      'vazio': '',
      'só espaços': '   \n  \n',
      'só BOM': '﻿',
      'aspas sem fechar': 'a,"b,c\nd,e',
      'aspas no meio do campo': 'Mangueira 1/2" preta,10\nx,y',
      'CRLF do Windows': 'a,b\r\nc,d\r\n',
      'CR sozinho (Mac antigo)': 'a,b\rc,d',
      'ponto e vírgula': 'a;b;c\n1;2;3',
      'tabulação': 'a\tb\n1\t2',
      'linha gigante': 'x',
      'caracteres de controle': 'a\u0000b,c\u0007',
      'emoji': '🌱,☕\n1,2',
    };
    casos.forEach((nome, texto) {
      test(nome, () {
        final entrada = nome == 'linha gigante' ? 'x,' * 200000 : texto;
        expect(() => lerCsv(entrada), returnsNormally);
      });
    });
    test('CRLF não deixa \\r grudado no último campo', () {
      expect(lerCsv('a,b\r\nc,d\r\n'), [
        ['a', 'b'],
        ['c', 'd'],
      ]);
    });
    test('aspas duplas escapadas', () {
      expect(lerCsv('"Adubo ""top""",2'), [
        ['Adubo "top"', '2'],
      ]);
    });
    test('quebra de linha dentro de aspas fica no campo', () {
      expect(lerCsv('"linha1\nlinha2",x'), [
        ['linha1\nlinha2', 'x'],
      ]);
    });
    test(
      'aspas abertas e nunca fechadas não engolem o resto do arquivo calado',
      skip:
          'PROBLEMA P14: uma aspa sem par (arquivo editado à mão) junta todas '
          'as linhas seguintes num campo só; as compras dali para baixo somem '
          'sem aviso',
      () {
        final linhas = lerCsv('a,b\n"quebrado,1\nc,d\ne,f\n');
        expect(linhas.length, greaterThanOrEqualTo(4));
      },
    );
  });

  group('lerPlanilha (Nf 2026)', () {
    test('arquivo que não é a planilha: frase clara', () {
      for (final texto in ['', 'nome,idade\nJoão,3', '%PDF-1.4 binário']) {
        expect(() => lerPlanilha(texto), throwsA(isA<FormatException>()));
      }
    });
    test('só o cabeçalho: zero compras, sem erro', () {
      expect(lerPlanilha(cabecalho).itens, isEmpty);
    });
    test('cabeçalho com acento/caixa/espaço diferente é reconhecido', () {
      final bagunca = cabecalhoDaPlanilha
          .map((c) => ' ${c.toUpperCase()} ')
          .join(',');
      expect(() => lerPlanilha('$bagunca\n'), returnsNormally);
    });
    test('colunas em outra ordem', () {
      final invertido = cabecalhoDaPlanilha.reversed.join(',');
      expect(() => lerPlanilha('$invertido\n'), returnsNormally);
    });
    test('linha com menos colunas que o cabeçalho', () {
      final r = lerPlanilha('$cabecalho\nAdubo');
      expect(r.itens.single.produto, 'Adubo');
    });
    test('linha com colunas a mais', () {
      final r = lerPlanilha('$cabecalho\nAdubo${',x' * 50}');
      expect(r.itens, hasLength(1));
    });
    test('mesma planilha lida duas vezes dá o mesmo resultado', () {
      final a = lerPlanilha(planilhaBoa);
      final b = lerPlanilha(planilhaBoa);
      expect(
        b.itens.map((i) => i.chaveDuplicata),
        a.itens.map((i) => i.chaveDuplicata),
      );
    });
    test('escrever e ler de volta não perde nada (ida e volta)', () {
      final a = lerPlanilha(planilhaBoa).itens;
      final b = lerPlanilha(escreverPlanilha(a)).itens;
      expect(b.length, a.length);
      for (var i = 0; i < a.length; i++) {
        expect(b[i].chaveDuplicata, a[i].chaveDuplicata);
        expect(b[i].valorTotal, a[i].valorTotal);
        expect(b[i].data, a[i].data);
      }
    });
    test('produto com vírgula, aspas, ; e quebra de linha sobrevive', () {
      final idx = cabecalhoDaPlanilha.indexOf('Produto');
      final campos = List.filled(cabecalhoDaPlanilha.length, '');
      campos[idx] = '"Adubo ""20-05-20"", saco; 50kg\nlote 2"';
      final r = lerPlanilha('$cabecalho\n${campos.join(',')}');
      expect(r.itens.single.produto, contains('20-05-20'));
      final volta = lerPlanilha(escreverPlanilha(r.itens));
      expect(volta.itens.single.produto, r.itens.single.produto);
    });
    test('10.000 linhas leem em menos de 5 segundos', () {
      final linha = lerPlanilha(planilhaBoa).itens.isEmpty
          ? 'Adubo'
          : escreverPlanilha([lerPlanilha(planilhaBoa).itens.first])
                .split('\n')[1];
      final grande = StringBuffer(cabecalho);
      for (var i = 0; i < 10000; i++) {
        grande.write('\n$linha');
      }
      final relogio = Stopwatch()..start();
      final r = lerPlanilha(grande.toString());
      expect(r.itens, hasLength(10000));
      expect(relogio.elapsed, lessThan(const Duration(seconds: 5)));
    });
    test(
      'valor negativo (devolução/desconto) gera aviso em vez de sumir',
      skip:
          'PROBLEMA P13: uma linha com "Valor total" negativo (ex.: '
          'devolução) perde o valor sem aviso nenhum; o total do ano fica '
          'maior que o real',
      () {
        final idxP = cabecalhoDaPlanilha.indexOf('Produto');
        final idxV = cabecalhoDaPlanilha.indexOf('Valor total');
        final campos = List.filled(cabecalhoDaPlanilha.length, '');
        campos[idxP] = 'Devolução adubo';
        campos[idxV] = '"-150,00"';
        final r = lerPlanilha('$cabecalho\n${campos.join(',')}');
        expect(r.avisos, isNotEmpty);
      },
    );
    test('valor e data estragados geram aviso, não erro', () {
      final idxP = cabecalhoDaPlanilha.indexOf('Produto');
      final idxV = cabecalhoDaPlanilha.indexOf('Valor total');
      final idxD = cabecalhoDaPlanilha.indexOf('Data');
      final campos = List.filled(cabecalhoDaPlanilha.length, '');
      campos[idxP] = 'Adubo';
      campos[idxV] = '#REF!';
      campos[idxD] = '31/02/2026';
      final r = lerPlanilha('$cabecalho\n${campos.join(',')}');
      expect(r.avisos, hasLength(2));
      expect(r.itens.single.valorTotal, isNull);
    });
  });

  group('NF-e XML', () {
    final estragados = <String, String>{
      'vazio': '',
      'texto': 'nota fiscal',
      'HTML de erro da SEFAZ': '<html><body>Erro 500</body></html>',
      'XML cortado no meio': xmlBom.substring(0, xmlBom.length ~/ 2),
      'sem infNFe': '<nfeProc><NFe></NFe></nfeProc>',
      'infNFe vazio': '<NFe><infNFe Id="NFe1"/></NFe>',
      'PDF': '%PDF-1.7\n%âãÏÓ',
      'bomba de entidades': '''<?xml version="1.0"?>
<!DOCTYPE lolz [<!ENTITY lol "lol"><!ENTITY lol2 "&lol;&lol;&lol;&lol;&lol;&lol;&lol;&lol;&lol;&lol;"><!ENTITY lol3 "&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;&lol2;"><!ENTITY lol4 "&lol3;&lol3;&lol3;&lol3;&lol3;&lol3;&lol3;&lol3;&lol3;&lol3;">]>
<NFe><infNFe Id="NFe1"><det><prod><xProd>&lol4;</xProd></prod></det></infNFe></NFe>''',
      'entidade externa (XXE)': '''<?xml version="1.0"?>
<!DOCTYPE x [<!ENTITY segredo SYSTEM "file:///etc/passwd">]>
<NFe><infNFe Id="NFe1"><det><prod><xProd>&segredo;</xProd></prod></det></infNFe></NFe>''',
    };
    estragados.forEach((nome, xml) {
      test('$nome: recusa com frase ou lê sem travar', () {
        expect(() => lerNotaXml(xml), soErroComFrase());
      });
    });
    test('XXE não lê arquivo do computador', () {
      try {
        final n = lerNotaXml(estragados['entidade externa (XXE)']!);
        for (final i in n.itens) {
          expect(i.descricaoOriginal, isNot(contains('root:')));
        }
      } on NotaInvalidaException {
        // recusar também está certo
      }
    });
    test('números estragados no XML viram zero, não erro', () {
      final xml = xmlBom.replaceFirst(
        RegExp(r'<vProd>[^<]*</vProd>'),
        '<vProd>abc</vProd>',
      );
      final n = lerNotaXml(xml);
      expect(n.itens.first.valorProdutos, 0);
    });
    test(
      '"NaN" ou "Infinity" no XML não chegam às contas',
      skip:
          'PROBLEMA P15: double.tryParse aceita "NaN" e "Infinity"; um XML '
          'com esse texto leva NaN para a prévia e a tela de reais quebra '
          '(ver P5)',
      () {
        final xml = xmlBom.replaceFirst(
          RegExp(r'<vProd>[^<]*</vProd>'),
          '<vProd>NaN</vProd>',
        );
        final n = lerNotaXml(xml);
        for (final i in n.itens) {
          expect(i.valorProdutos.isFinite, isTrue);
          expect(i.quantidade.isFinite, isTrue);
        }
        for (final l in linhasDaNota(n, HistoricoCompras(const []))) {
          expect(() => reais(l.item.valorTotal ?? 0), returnsNormally);
        }
      },
    );
    test('a mesma nota duas vezes é reconhecida como repetida', () {
      final n = lerNotaXml(xmlBom);
      final primeira = linhasDaNota(n, HistoricoCompras(const []));
      final segunda = linhasDaNota(
        n,
        HistoricoCompras([for (final l in primeira) l.item]),
      );
      expect(segunda.every((l) => l.notaJaExiste), isTrue);
    });
    test('XML com 2.000 itens lê rápido', () {
      final det = RegExp(r'<det [\s\S]*?</det>').firstMatch(xmlBom)!.group(0)!;
      final grande = xmlBom.replaceFirst(det, det * 2000);
      final relogio = Stopwatch()..start();
      final n = lerNotaXml(grande);
      expect(n.itens.length, greaterThanOrEqualTo(2000));
      expect(relogio.elapsed, lessThan(const Duration(seconds: 10)));
    });
  });

  group('abas de despesas', () {
    final cadastro = File('test/despesas/arquivos/cadastro_de_contas.csv')
        .readAsStringSync();
    final pagamentos = File('test/despesas/arquivos/pagamentos.csv')
        .readAsStringSync();
    for (final texto in ['', 'a,b,c', '﻿', 'Nome da conta']) {
      test('aba irreconhecível "$texto": frase clara', () {
        expect(() => lerAbaDespesas(texto), throwsA(isA<FormatException>()));
      });
    }
    test('arquivos de exemplo continuam lendo', () {
      expect(() => lerAbaDespesas(cadastro), returnsNormally);
      expect(() => lerAbaDespesas(pagamentos), returnsNormally);
    });
    test('pagamento com valor, forma e data estragados vira aviso', () {
      final linhas = pagamentos.split('\n');
      final cab = linhas.first;
      final n = cab.split(',').length;
      final lixo = List.filled(n, '???').join(',');
      final r = lerAbaDespesas('$cab\n$lixo\n');
      expect(r.avisos, isNotEmpty);
    });
    test('linhas cortadas (menos colunas) não quebram', () {
      final cab = pagamentos.split('\n').first;
      expect(() => lerAbaDespesas('$cab\nDrone | 2026-10\n'), returnsNormally);
    });
  });

  group('aba da folha', () {
    final aba = File('test/folha/arquivos/aba_exemplo.csv').readAsStringSync();
    for (final texto in ['', 'x,y', 'Cód.,Funcionário']) {
      test('aba irreconhecível "$texto": frase clara', () {
        expect(() => lerAbaFolha(texto), throwsA(isA<FormatException>()));
      });
    }
    test('exemplo lê e a ida e volta não muda os totais', () {
      final a = lerAbaFolha(aba).dados;
      final b = lerAbaFolha(escreverFolha(a)).dados;
      expect(b.lancamentos.length, a.lancamentos.length);
      for (var i = 0; i < a.lancamentos.length; i++) {
        expect(b.lancamentos[i].liquido, a.lancamentos[i].liquido);
        expect(b.lancamentos[i].mes, a.lancamentos[i].mes);
      }
    });
    test('arquivo cortado no meio lê o que der, sem erro técnico', () {
      for (var corte = 10; corte < aba.length; corte += aba.length ~/ 15) {
        expect(
          () => lerAbaFolha(aba.substring(0, corte)),
          soErroComFrase(),
          reason: 'corte em $corte',
        );
      }
    });
  });
}
