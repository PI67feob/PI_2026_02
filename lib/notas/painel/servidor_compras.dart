import 'dart:convert';
import 'dart:io';

import 'package:caderno_fazenda/notas/compras_repository.dart';
import 'package:caderno_fazenda/notas/conferencia_notas.dart';
import 'package:caderno_fazenda/notas/consultas_compras.dart';
import 'package:caderno_fazenda/notas/item_nota.dart';
import 'package:caderno_fazenda/notas/nfe_xml.dart';
import 'package:caderno_fazenda/notas/numeros_br.dart';
import 'package:caderno_fazenda/notas/painel/pagina_painel.dart';
import 'package:caderno_fazenda/notas/planilha_csv.dart';
import 'package:caderno_fazenda/painel_web/ativos_carbon.dart';

/// O painel no navegador: uma página com abas (resumo, mês a mês, tipo, loja,
/// produtos, preço, notas, importar, conferir) e uma pequena API em JSON.
///
/// Só escuta no próprio computador (127.0.0.1): ninguém da rede acessa. Toda
/// conta é feita aqui, pelas mesmas funções do menu do terminal
/// (`consultas_compras.dart`, `nfe_xml.dart`...): a página só desenha.
class ServidorCompras {
  final ComprasRepository compras;
  final DateTime Function() agora;

  ServidorCompras(this.compras, {DateTime Function()? agora})
    : agora = agora ?? DateTime.now;

  /// Abre o servidor na [porta] e devolve o [HttpServer] já escutando.
  Future<HttpServer> iniciar({int porta = 8080}) async {
    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, porta);
    servidor.listen(atender);
    return servidor;
  }

  /// Atende um pedido HTTP. Com [prefixo] (ex.: `/compras`), o painel de
  /// compras funciona dentro de outro servidor, no endereço `/compras/`.
  Future<void> atender(HttpRequest pedido, {String prefixo = ''}) async {
    var caminho = pedido.uri.path;
    if (prefixo.isNotEmpty &&
        caminho.startsWith(prefixo) &&
        caminho != prefixo) {
      caminho = caminho.substring(prefixo.length);
    }
    if (await tentarServirAtivoCarbon(pedido, caminho)) {
      return;
    }
    final resposta = pedido.response;
    try {
      caminho = pedido.uri.path;
      if (prefixo.isNotEmpty && caminho == prefixo) {
        // Sem a barra no fim, os endereços relativos da página quebrariam.
        resposta.statusCode = HttpStatus.movedPermanently;
        resposta.headers.set(HttpHeaders.locationHeader, '$prefixo/');
        return;
      }
      if (caminho.startsWith(prefixo)) {
        caminho = caminho.substring(prefixo.length);
      }
      if (pedido.method == 'GET' &&
          (caminho == '/' || caminho == '/index.html')) {
        resposta.headers.contentType = ContentType.html;
        resposta.write(paginaDoPainel);
      } else if (caminho.startsWith('/api/')) {
        final corpo = pedido.method == 'POST'
            ? await utf8.decoder.bind(pedido).join()
            : '';
        if (caminho == '/api/exportar.csv') {
          final itens = maisRecentes(await compras.listarTodos());
          resposta.headers
            ..contentType = ContentType('text', 'csv', charset: 'utf-8')
            ..set(
              'Content-Disposition',
              'attachment; filename="nf_${dataIso(agora())}.csv"',
            );
          resposta.write(escreverPlanilha(itens));
        } else {
          final dados = await responder(
            pedido.method,
            caminho,
            pedido.uri.queryParameters,
            corpo,
          );
          resposta.headers.contentType = ContentType.json;
          resposta.write(jsonEncode(dados));
        }
      } else {
        resposta.statusCode = HttpStatus.notFound;
        resposta.write('Página não encontrada');
      }
    } on _ErroDoPedido catch (erro) {
      resposta.statusCode = HttpStatus.badRequest;
      resposta.headers.contentType = ContentType.json;
      resposta.write(jsonEncode({'erro': erro.mensagem}));
    } catch (erro) {
      resposta.statusCode = HttpStatus.internalServerError;
      resposta.headers.contentType = ContentType.json;
      resposta.write(jsonEncode({'erro': 'Algo deu errado: $erro'}));
    } finally {
      await resposta.close();
    }
  }

  /// A API, separada do HTTP para dar para testar sem abrir porta.
  Future<Object?> responder(
    String metodo,
    String caminho,
    Map<String, String> parametros,
    String corpo,
  ) async {
    final todos = await compras.listarTodos();
    final periodo = _periodo(parametros);
    final itens = periodo.filtrar(todos);
    switch ((metodo, caminho)) {
      case ('GET', '/api/resumo'):
        return _resumo(todos, itens, periodo);
      case ('GET', '/api/meses'):
        return [
          for (final m in gastosPorMes(itens))
            {
              'rotulo': m.rotulo,
              'ano': m.ano,
              'mes': m.mes,
              'total': m.total,
              'compras': m.linhas,
            },
        ];
      case ('GET', '/api/grupos'):
        final por = parametros['por'] ?? 'especie';
        final List<Grupo> grupos = switch (por) {
          'loja' => agrupar(itens, (i) => i.loja),
          'produto' => agrupar(itens, (i) => i.produto),
          'tipo' => porTipo(itens),
          _ => agrupar(itens, (i) => i.especie),
        };
        return [for (final g in grupos) _grupo(g)];
      case ('GET', '/api/produtos'):
        return [
          for (final (nome, vezes) in produtosParecidos(
            itens,
            parametros['busca'] ?? '',
          ).take(30))
            {'nome': nome, 'vezes': vezes},
        ];
      case ('GET', '/api/preco'):
        final h = historicoDePreco(itens, parametros['produto'] ?? '');
        if (h == null) {
          return null;
        }
        return {
          'produto': h.produto,
          'unidade': h.unidade,
          'menor': h.menor,
          'maior': h.maior,
          'medio': h.medio,
          'variacaoTotal': h.variacaoTotal,
          'pontos': [
            for (final p in h.pontos)
              {..._item(p.item), 'preco': p.preco, 'variacao': p.variacao},
          ],
        };
      case ('GET', '/api/procurar'):
        return [
          for (final i in procurar(itens, parametros['q'] ?? '').take(300))
            _item(i),
        ];
      case ('GET', '/api/notas'):
        return [
          for (final n in notasFiscais(itens))
            {
              'loja': n.loja,
              'numero': n.numero,
              'data': n.data == null ? null : dataBr(n.data!),
              'total': n.total,
              'itens': [for (final i in n.itens) _item(i)],
            },
        ];
      case ('GET', '/api/conferencia'):
        return [
          for (final p in conferirCompras(todos))
            {
              'tipo': p.tipo.name,
              'titulo': p.tipo.titulo,
              'detalhe': p.detalhe,
              'ids': [for (final i in p.itens) i.id],
            },
        ];
      case ('POST', '/api/xml/previa'):
        return _previaXml(corpo, todos);
      case ('POST', '/api/xml/gravar'):
        return _gravarLinhas(corpo);
      case ('POST', '/api/planilha/previa'):
        return _previaPlanilha(corpo, todos);
      case ('POST', '/api/planilha/gravar'):
        return _gravarPlanilha(corpo, todos);
      case ('POST', '/api/duplicadas/apagar'):
        var apagadas = 0;
        for (final p in conferirCompras(todos)) {
          if (p.tipo == TipoProblema.duplicada) {
            for (final copia in p.itens.skip(1)) {
              if (await compras.remover(copia.id!)) {
                apagadas++;
              }
            }
          }
        }
        return {'apagadas': apagadas};
    }
    throw _ErroDoPedido('Endereço desconhecido: $metodo $caminho');
  }

  Periodo _periodo(Map<String, String> p) {
    final inicio = lerDataBr(p['inicio']);
    final fim = lerDataBr(p['fim']);
    if (inicio == null && fim == null) {
      return const Periodo.tudo();
    }
    return Periodo(
      inicio,
      fim,
      p['nome'] ??
          'De ${inicio == null ? '...' : dataBr(inicio)} a '
              '${fim == null ? '...' : dataBr(fim)}',
    );
  }

  Map<String, Object?> _resumo(
    List<ItemNota> todos,
    List<ItemNota> itens,
    Periodo periodo,
  ) {
    final r = resumir(itens);
    final datas = [for (final i in todos) ?i.data]..sort();
    final maior = r.maiorCompra;
    return {
      'origem': compras.origem,
      'totalDeCompras': todos.length,
      'primeiraDataGeral': datas.isEmpty ? null : dataIso(datas.first),
      'ultimaDataGeral': datas.isEmpty ? null : dataIso(datas.last),
      'hoje': dataIso(agora()),
      'periodo': periodo.descricao,
      'total': r.total,
      'linhas': r.linhas,
      'notas': r.notas,
      'primeiraData': r.primeiraData == null ? null : dataBr(r.primeiraData!),
      'ultimaData': r.ultimaData == null ? null : dataBr(r.ultimaData!),
      'mediaPorMes': r.mediaPorMes,
      'maiorCompra': maior == null ? null : _item(maior),
      'especies': [for (final g in r.topEspecies) _grupo(g)],
      'lojas': [for (final g in r.topLojas) _grupo(g)],
      'ultimas': [for (final i in maisRecentes(itens).take(8)) _item(i)],
      'problemas': conferirCompras(todos).length,
    };
  }

  Map<String, Object?> _grupo(Grupo g) {
    final q = g.quantidadeTotal;
    return {
      'nome': g.nome,
      'total': g.total,
      'percentual': g.percentual,
      'compras': g.itens.length,
      'notas': g.quantidadeDeNotas,
      'quantidade': q?.quantidade,
      'unidade': q?.unidade,
    };
  }

  static Map<String, Object?> _item(ItemNota i) {
    return {
      'id': i.id,
      'produto': i.produto,
      'data': i.data == null ? null : dataBr(i.data!),
      'quantidade': i.quantidade,
      'unidade': i.unidade,
      'unidadeCurta': i.unidadeCurta,
      'especie': i.especie,
      'descricao': i.descricao,
      'loja': i.loja,
      'numeroNf': i.numeroNf,
      'valorUnidade': i.valorUnidade,
      'valorTotal': i.valorTotal,
      'origem': i.origem,
      'link': i.link,
    };
  }

  static ItemNota _deJson(Map<String, dynamic> j) {
    double? n(Object? v) => v == null ? null : (v as num).toDouble();
    return ItemNota(
      produto: (j['produto'] ?? '').toString(),
      data: lerDataBr(j['data']?.toString()),
      quantidade: n(j['quantidade']),
      unidade: (j['unidade'] ?? 'Unidade').toString(),
      especie: (j['especie'] ?? '').toString(),
      descricao: (j['descricao'] ?? '').toString(),
      loja: (j['loja'] ?? '').toString(),
      numeroNf: (j['numeroNf'] ?? '').toString(),
      valorUnidade: n(j['valorUnidade']),
      valorTotal: n(j['valorTotal']),
      origem: (j['origem'] ?? origemNotaFiscal).toString(),
      link: (j['link'] ?? '').toString(),
    );
  }

  Object _previaXml(String corpo, List<ItemNota> todos) {
    final arquivos = (jsonDecode(corpo) as List).cast<Map<String, dynamic>>();
    final historico = HistoricoCompras(todos);
    return [
      for (final a in arquivos)
        () {
          try {
            final nota = lerNotaXml(a['conteudo'].toString());
            final linhas = linhasDaNota(nota, historico);
            return {
              'arquivo': a['nome'],
              'numero': nota.numero,
              'loja': linhas.isEmpty ? nota.fantasia : linhas.first.item.loja,
              'data': nota.data == null ? null : dataBr(nota.data!),
              'valorNota': nota.valorNota,
              'avisos': nota.avisos,
              'jaExiste': linhas.isNotEmpty && linhas.first.notaJaExiste,
              'linhas': [
                for (final l in linhas)
                  {
                    ..._item(l.item),
                    'original': l.textoOriginal,
                    'fonte': l.fonte,
                    'observacoes': l.observacoes,
                  },
              ],
            };
          } on NotaInvalidaException catch (erro) {
            return {'arquivo': a['nome'], 'erro': erro.mensagem};
          }
        }(),
    ];
  }

  Future<Object> _gravarLinhas(String corpo) async {
    final linhas = (jsonDecode(corpo) as List).cast<Map<String, dynamic>>();
    final itens = [for (final l in linhas) _deJson(l)];
    await compras.adicionar(itens);
    return {'gravadas': itens.length};
  }

  Object _previaPlanilha(String corpo, List<ItemNota> todos) {
    final LeituraPlanilha leitura;
    try {
      leitura = lerPlanilha(corpo);
    } on FormatException catch (erro) {
      throw _ErroDoPedido(erro.message);
    }
    final (limpos, repetidas) = semDuplicadas(leitura.itens);
    final existentes = {for (final i in todos) i.chaveDuplicata};
    return {
      'lidas': leitura.itens.length,
      'vazias': leitura.linhasVazias,
      'repetidas': repetidas,
      'total': resumir(limpos).total,
      'novas': limpos
          .where((i) => !existentes.contains(i.chaveDuplicata))
          .length,
      'jaGuardadas': todos.length,
      'avisos': leitura.avisos,
    };
  }

  Future<Object> _gravarPlanilha(String corpo, List<ItemNota> todos) async {
    final pedido = jsonDecode(corpo) as Map<String, dynamic>;
    final leitura = lerPlanilha(pedido['csv'].toString());
    final (limpos, _) = semDuplicadas(leitura.itens);
    if (pedido['modo'] == 'trocar') {
      await compras.substituirTudo(limpos);
      return {'gravadas': limpos.length};
    }
    final existentes = {for (final i in todos) i.chaveDuplicata};
    final novas = limpos
        .where((i) => !existentes.contains(i.chaveDuplicata))
        .toList();
    await compras.adicionar(novas);
    return {'gravadas': novas.length};
  }
}

class _ErroDoPedido implements Exception {
  final String mensagem;

  const _ErroDoPedido(this.mensagem);
}
