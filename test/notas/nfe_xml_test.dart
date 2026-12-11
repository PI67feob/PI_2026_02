import 'dart:io';

import 'package:caderno_fazenda/notas/item_nota.dart';
import 'package:caderno_fazenda/notas/nfe_xml.dart';
import 'package:test/test.dart';

void main() {
  final xml = File('test/notas/arquivos/nota_exemplo.xml').readAsStringSync();

  group('lerNotaXml', () {
    final nota = lerNotaXml(xml);

    test('lê cabeçalho, emitente e totais', () {
      expect(nota.numero, '1234');
      expect(nota.data, DateTime(2026, 11, 10));
      expect(nota.fantasia, 'AGRO EXEMPLO');
      expect(nota.valorNota, 8362.26);
      expect(nota.itens, hasLength(3));
      expect(nota.devolucao, isFalse);
    });

    test('valor do item é produtos menos desconto', () {
      expect(nota.itens[0].liquido, 1470);
      expect(nota.itens[2].liquido, 842.26);
      expect(nota.somaDosItens, 8312.26);
    });

    test('avisa o frete que não entra nas linhas', () {
      expect(nota.avisos.single, contains('frete'));
    });

    test('arquivo que não é NF-e é recusado com mensagem clara', () {
      expect(() => lerNotaXml('<a/>'), throwsA(isA<NotaInvalidaException>()));
      expect(
        () => lerNotaXml('isto não é xml'),
        throwsA(isA<NotaInvalidaException>()),
      );
    });
  });

  group('quantidadeDaPlanilha', () {
    final nota = lerNotaXml(xml);

    test('embalagem de 20 L vira litros e mantém o preço da embalagem', () {
      final q = quantidadeDaPlanilha(nota.itens[0]);
      expect(q.quantidade, 60);
      expect(q.unidade, 'Litros');
      expect(q.valorUnidade, 490);
    });

    test(
      'tonelada vira kg (corrige o importador antigo, que deixava 2 kg)',
      () {
        final q = quantidadeDaPlanilha(nota.itens[1]);
        expect(q.quantidade, 2000);
        expect(q.unidade, 'Kg');
        expect(q.valorUnidade, 3000);
      },
    );

    test('metro não existe no dropdown: vira Unidade com observação', () {
      final q = quantidadeDaPlanilha(nota.itens[2]);
      expect(q.unidade, 'Unidade');
      expect(q.quantidade, 70);
      expect(q.obs.single, contains('metros'));
    });
  });

  group('linhasDaNota', () {
    test('sem histórico: nome curto e tipo pelo NCM', () {
      final linhas = linhasDaNota(lerNotaXml(xml), HistoricoCompras([]));
      expect(linhas[0].item.produto, 'Herbicida teste');
      expect(linhas[0].item.especie, 'Insumos');
      expect(linhas[0].item.descricao, 'Herbicida');
      expect(linhas[0].item.loja, 'Agro Exemplo');
      expect(linhas[0].observacoes.join(), contains('desconto'));
      expect(linhas[1].item.descricao, 'Fertilizante');
      expect(linhas.every((l) => !l.notaJaExiste), isTrue);
    });

    test('usa o nome e a loja que já estão na planilha', () {
      final historico = HistoricoCompras([
        ItemNota(
          produto: 'Herbicida teste',
          especie: 'Insumos',
          descricao: 'Herbicida',
          loja: 'Agro exemplo',
          numeroNf: '999',
        ),
      ]);
      final linhas = linhasDaNota(lerNotaXml(xml), historico);
      expect(linhas[0].item.loja, 'Agro exemplo');
      expect(linhas[0].fonte, contains('planilha'));
    });

    test('nota que já está na planilha é marcada', () {
      final historico = HistoricoCompras([
        ItemNota(produto: 'Qualquer', loja: 'Agro Exemplo', numeroNf: '1234'),
      ]);
      final linhas = linhasDaNota(lerNotaXml(xml), historico);
      expect(linhas.every((l) => l.notaJaExiste), isTrue);
    });
  });

  test('nomeCurto tira códigos, medidas e o que vem depois do traço', () {
    expect(
      nomeCurto('CONECTOR DERIV P/ CABO P16-150MM / D04-35MM - CDP 150'),
      'Conector deriv p/ cabo p16-150mm',
    );
    expect(nomeCurto('BATERIA ALC 9 V (BLACK DECKER)'), 'Bateria alc 9 v');
  });
}
