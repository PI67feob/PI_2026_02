import 'dart:convert';

import 'package:caderno_fazenda/cli/formato.dart';
import 'package:caderno_fazenda/logica/calculo_estoque.dart';
import 'package:caderno_fazenda/models/aplicador.dart';
import 'package:caderno_fazenda/models/area.dart';
import 'package:caderno_fazenda/models/insumo.dart';
import 'package:caderno_fazenda/models/motivo_reaplicacao.dart';
import 'package:caderno_fazenda/models/operacao.dart';
import 'package:caderno_fazenda/models/talhao.dart';
import 'package:caderno_fazenda/repositories/inicializador_banco.dart';
import 'package:caderno_fazenda/services/consulta_fazenda_service.dart';
import 'package:caderno_fazenda/services/parametros_operacionais.dart';

const _htmlEscape = HtmlEscape();

String _esc(Object? valor) => _htmlEscape.convert(valor?.toString() ?? '');

/// Dados já carregados para renderizar qualquer aba do Painel Rural.
class DadosTelaPainel {
  final String abaAtiva;
  final ResultadoInicializacaoBanco statusBanco;
  final ParametrosOperacionais parametros;
  final String? mensagemOk;
  final String? mensagemErro;

  final List<Area> areas;
  final List<Talhao> talhoes;
  final List<Insumo> insumos;
  final List<Aplicador> aplicadores;
  final List<Operacao> operacoes;
  final List<String> safras;

  final String? filtroSafra;
  final int? filtroAreaId;
  final int? filtroTalhaoId;
  final int? filtroInsumoId;
  final bool filtroApenasAlertas;

  final ResumoEstoque? estoque;
  final List<ConsumoTalhaoSafra>? consumoTalhaoSafra;
  final RelatorioDesperdicio? desperdicio;
  final HistoricoFazenda? historico;

  const DadosTelaPainel({
    required this.abaAtiva,
    required this.statusBanco,
    required this.parametros,
    required this.areas,
    required this.talhoes,
    required this.insumos,
    required this.aplicadores,
    required this.operacoes,
    required this.safras,
    this.mensagemOk,
    this.mensagemErro,
    this.filtroSafra,
    this.filtroAreaId,
    this.filtroTalhaoId,
    this.filtroInsumoId,
    this.filtroApenasAlertas = false,
    this.estoque,
    this.consumoTalhaoSafra,
    this.desperdicio,
    this.historico,
  });
}

/// Gera o HTML completo das páginas do Painel Rural.
String renderizarPaginaPainel(DadosTelaPainel dados) {
  final buffer = StringBuffer();
  final offline = !dados.statusBanco.conectadoAoBanco;

  buffer.writeln('''
<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Caderno da Fazenda — Controle de Insumos</title>
  <style>
    :root {
      --verde: #1f5c2e;
      --verde-escuro: #164220;
      --fundo: #f5f6f2;
      --cartao: #ffffff;
      --borda: #cbd5c0;
      --texto: #1b241c;
      --suave: #4a5a4c;
      --alerta-bg: #fff3cd;
      --alerta-borda: #d99b00;
      --erro-bg: #fde8e8;
      --erro-borda: #b91c1c;
      --ok-bg: #e6f4ea;
      --ok-borda: #1f7a3e;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: "Segoe UI", Tahoma, Arial, sans-serif;
      font-size: 18px;
      line-height: 1.45;
      color: var(--texto);
      background: var(--fundo);
    }
    header {
      background: var(--verde);
      color: #fff;
      padding: 18px 20px;
    }
    header h1 {
      margin: 0 0 6px 0;
      font-size: 26px;
    }
    .subtitulo-topo {
      font-size: 16px;
      opacity: 0.95;
    }
    .container {
      max-width: 1120px;
      margin: 0 auto;
      padding: 18px 16px 48px 16px;
    }
    .banner {
      border-radius: 10px;
      padding: 16px 18px;
      margin-bottom: 18px;
      border: 2px solid;
      font-weight: 600;
    }
    .banner-offline {
      background: var(--alerta-bg);
      border-color: var(--alerta-borda);
      color: #5a3e00;
    }
    .banner-online {
      background: var(--ok-bg);
      border-color: var(--ok-borda);
      color: #124d26;
    }
    .banner-erro {
      background: var(--erro-bg);
      border-color: var(--erro-borda);
      color: #7f1d1d;
    }
    .abas {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(165px, 1fr));
      gap: 10px;
      margin-bottom: 20px;
    }
    .aba {
      display: flex;
      align-items: center;
      justify-content: center;
      text-align: center;
      min-height: 58px;
      padding: 12px 14px;
      background: var(--cartao);
      border: 2px solid var(--verde);
      border-radius: 10px;
      color: var(--verde-escuro);
      text-decoration: none;
      font-weight: 700;
      font-size: 17px;
    }
    .aba.ativa {
      background: var(--verde);
      color: #ffffff;
    }
    .cartao {
      background: var(--cartao);
      border: 1px solid var(--borda);
      border-radius: 12px;
      padding: 20px;
      margin-bottom: 18px;
    }
    h2 {
      margin: 0 0 12px 0;
      font-size: 22px;
      color: var(--verde-escuro);
    }
    h3 {
      margin: 0 0 10px 0;
      font-size: 19px;
    }
    .passo {
      border-left: 6px solid var(--verde);
      padding-left: 16px;
      margin-bottom: 22px;
    }
    label {
      display: block;
      font-weight: 700;
      margin: 12px 0 6px 0;
    }
    input[type="text"],
    input[type="number"],
    input[type="date"],
    select,
    textarea {
      width: 100%;
      min-height: 50px;
      padding: 10px 12px;
      font-size: 18px;
      border: 2px solid #96a596;
      border-radius: 8px;
      background: #fff;
      color: var(--texto);
    }
    .grid-2 {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(260px, 1fr));
      gap: 14px;
    }
    .grid-cards {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
      gap: 14px;
      margin-bottom: 18px;
    }
    .indicador {
      background: #f0f5ef;
      border: 2px solid var(--borda);
      border-radius: 10px;
      padding: 16px;
    }
    .indicador .rotulo {
      font-size: 15px;
      color: var(--suave);
      font-weight: 700;
    }
    .indicador .valor {
      font-size: 26px;
      font-weight: 800;
      color: var(--verde-escuro);
      margin-top: 4px;
    }
    .lista-check {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
      gap: 10px;
      margin-top: 8px;
    }
    .check-grande {
      display: flex;
      align-items: center;
      gap: 10px;
      min-height: 52px;
      padding: 10px 14px;
      border: 2px solid var(--borda);
      border-radius: 8px;
      background: #fafcf9;
      font-weight: 600;
      margin: 0;
      cursor: pointer;
    }
    .check-grande input {
      width: 24px;
      height: 24px;
      flex: 0 0 auto;
    }
    .btn {
      display: inline-block;
      min-height: 54px;
      padding: 14px 24px;
      font-size: 18px;
      font-weight: 700;
      border: none;
      border-radius: 10px;
      cursor: pointer;
      text-decoration: none;
      text-align: center;
      background: var(--verde);
      color: #fff;
      margin-top: 14px;
    }
    .btn-secundario {
      background: #3d5242;
      color: #fff;
    }
    .btn-pequeno {
      min-height: 44px;
      padding: 8px 14px;
      font-size: 16px;
      margin-top: 6px;
    }
    table {
      width: 100%;
      border-collapse: collapse;
      margin-top: 10px;
      font-size: 16px;
    }
    th, td {
      border-bottom: 1px solid var(--borda);
      padding: 10px 8px;
      text-align: left;
      vertical-align: top;
    }
    th {
      background: #eef3ea;
      font-weight: 700;
    }
    .tag {
      display: inline-block;
      padding: 4px 10px;
      border-radius: 6px;
      font-size: 14px;
      font-weight: 700;
    }
    .tag-ok { background: #dcfce7; color: #166534; }
    .tag-alerta { background: #fef3c7; color: #92400e; }
    .tag-critico { background: #fee2e2; color: #991b1b; }
    .dica {
      color: var(--suave);
      font-size: 16px;
      margin: 6px 0;
    }
    .tabela-scroll {
      overflow-x: auto;
    }
  </style>
</head>
<body>
  <header>
    <div class="container" style="padding: 0;">
      <h1>Caderno da Fazenda — Controle de Insumos</h1>
      <div class="subtitulo-topo">
        Origem dos dados: <strong>${_esc(dados.repositoriosDescricao)}</strong>
      </div>
    </div>
  </header>
  <main class="container">
''');

  if (offline) {
    buffer.writeln('''
    <div class="banner banner-offline">
      <div>AVISO SOBRE O BANCO NA AWS: ${_esc(dados.statusBanco.mensagemStatus)}</div>
      <div style="font-weight: 400; margin-top: 6px;">
        Você pode testar e registrar normalmente aqui; quando o banco da AWS for reconectado, basta configurar o arquivo <code>.env</code>.
      </div>
    </div>
''');
  } else {
    buffer.writeln('''
    <div class="banner banner-online">
      ${_esc(dados.statusBanco.mensagemStatus)}
    </div>
''');
  }

  if (dados.mensagemOk != null) {
    buffer.writeln(
      '<div class="banner banner-online">${_esc(dados.mensagemOk)}</div>',
    );
  }
  if (dados.mensagemErro != null) {
    buffer.writeln(
      '<div class="banner banner-erro">${_esc(dados.mensagemErro)}</div>',
    );
  }

  if (dados.talhoes.isEmpty && dados.insumos.isEmpty) {
    buffer.writeln('''
    <div class="cartao">
      <h2>Primeira vez usando?</h2>
      <p class="dica">Ainda não há talhões nem produtos cadastrados. Carregue os dados de exemplo da fazenda com um clique para testar agora:</p>
      <form method="post" action="/acao/exemplo">
        <button type="submit" class="btn">Carregar Dados de Exemplo da Fazenda</button>
      </form>
    </div>
''');
  }

  buffer.writeln('<nav class="abas" aria-label="Abas do sistema">');
  _escreverAba(buffer, 'aplicar', '1. Nova Aplicação', dados.abaAtiva);
  _escreverAba(buffer, 'estoque', '2. Estoque (Galpão)', dados.abaAtiva);
  _escreverAba(buffer, 'consumo', '3. Talhão e Safra', dados.abaAtiva);
  _escreverAba(buffer, 'desperdicio', '4. Desperdício', dados.abaAtiva);
  _escreverAba(buffer, 'historico', '5. Histórico', dados.abaAtiva);
  _escreverAba(buffer, 'cadastros', '6. Cadastros', dados.abaAtiva);
  // As compras e notas fiscais têm painel próprio em /compras/ (lib/notas).
  buffer.writeln('<a class="aba" href="/compras/">7. Compras e Notas</a>');
  buffer.writeln('</nav>');

  switch (dados.abaAtiva) {
    case 'estoque':
      _renderizarAbaEstoque(buffer, dados);
    case 'consumo':
      _renderizarAbaConsumo(buffer, dados);
    case 'desperdicio':
      _renderizarAbaDesperdicio(buffer, dados);
    case 'historico':
      _renderizarAbaHistorico(buffer, dados);
    case 'cadastros':
      _renderizarAbaCadastros(buffer, dados);
    case 'aplicar':
    default:
      _renderizarAbaAplicar(buffer, dados);
  }

  buffer.writeln('''
  </main>
</body>
</html>
''');

  return buffer.toString();
}

extension on DadosTelaPainel {
  String get repositoriosDescricao => statusBanco.repositorios.origem;
}

void _escreverAba(
  StringBuffer buffer,
  String codigo,
  String rotulo,
  String ativa,
) {
  final classe = codigo == ativa ? 'aba ativa' : 'aba';
  buffer.writeln('<a class="$classe" href="/?aba=$codigo">$rotulo</a>');
}

void _renderizarAbaAplicar(StringBuffer buffer, DadosTelaPainel dados) {
  final faltam = <String>[
    if (dados.operacoes.isEmpty) 'operação',
    if (dados.aplicadores.isEmpty) 'equipamento',
    if (dados.talhoes.isEmpty) 'talhão',
    if (dados.insumos.isEmpty) 'produto/insumo',
  ];

  buffer.writeln('<div class="cartao">');
  buffer.writeln('<h2>Anotar Nova Aplicação (3 Passos Simples)</h2>');
  if (faltam.isNotEmpty) {
    buffer.writeln(
      '<p>Antes de anotar uma aplicação, cadastre: <strong>${_esc(faltam.join(', '))}</strong> na aba <strong>6. Cadastros</strong> ou carregue os dados de exemplo acima.</p>',
    );
    buffer.writeln('</div>');
    return;
  }

  final hoje = DateTime.now();
  final dataPadrao =
      '${hoje.year.toString().padLeft(4, '0')}-'
      '${hoje.month.toString().padLeft(2, '0')}-'
      '${hoje.day.toString().padLeft(2, '0')}';

  buffer.writeln('<form method="post" action="/acao/aplicar">');

  // Passo 1
  buffer.writeln('<div class="passo">');
  buffer.writeln('<h3>Passo 1 — Onde aplicou e com qual equipamento</h3>');
  buffer.writeln('<div class="grid-2">');
  buffer.writeln('<div><label for="data">Data da aplicação</label>');
  buffer.writeln(
    '<input id="data" type="date" name="data" value="$dataPadrao" required></div>',
  );
  buffer.writeln('<div><label for="operacao_id">Trabalho (operação)</label>');
  buffer.writeln('<select id="operacao_id" name="operacao_id" required>');
  for (final op in dados.operacoes) {
    buffer.writeln('<option value="${op.id}">${_esc(op.descricao)}</option>');
  }
  buffer.writeln('</select></div>');
  buffer.writeln('</div>');

  buffer.writeln(
    '<label for="aplicador_id">Equipamento (trator, drone ou bomba)</label>',
  );
  buffer.writeln('<select id="aplicador_id" name="aplicador_id" required>');
  for (final ap in dados.aplicadores) {
    buffer.writeln(
      '<option value="${ap.id}">${_esc(ap.descreverCapacidade())}</option>',
    );
  }
  buffer.writeln('</select>');

  buffer.writeln('<label>Marque os talhões que receberam a aplicação</label>');
  buffer.writeln('<div class="lista-check">');
  for (final t in dados.talhoes) {
    buffer.writeln('''
      <label class="check-grande">
        <input type="checkbox" name="talhao_ids" value="${t.id}">
        <span>${_esc(descreverTalhao(t))}</span>
      </label>
''');
  }
  buffer.writeln('</div></div>');

  // Passo 2
  buffer.writeln('<div class="passo">');
  buffer.writeln('<h3>Passo 2 — Produto e quantidades</h3>');
  buffer.writeln('<div class="grid-2">');
  buffer.writeln('<div><label for="insumo_id">Produto (insumo)</label>');
  buffer.writeln('<select id="insumo_id" name="insumo_id" required>');
  for (final ins in dados.insumos) {
    buffer.writeln(
      '<option value="${ins.id}">${_esc(descreverInsumo(ins))}</option>',
    );
  }
  buffer.writeln('</select></div>');

  buffer.writeln('<div><label for="unidade">Medida da ficha</label>');
  buffer.writeln('<select id="unidade" name="unidade" required>');
  for (final u in const ['mL/ha', 'L/ha', 'L/1000L', 'g/ha', 'kg/ha']) {
    buffer.writeln('<option value="$u">$u</option>');
  }
  buffer.writeln('</select></div>');
  buffer.writeln('</div>');

  buffer.writeln('<div class="grid-2">');
  buffer.writeln(
    '<div><label for="taxa">Água/calda por hectare (L/ha)</label>'
    '<input id="taxa" type="text" name="taxa" value="10" placeholder="Ex.: 10" required></div>',
  );
  buffer.writeln(
    '<div><label for="dose_prevista">Quanto o agrônomo pediu (previsto)</label>'
    '<input id="dose_prevista" type="text" name="dose_prevista" placeholder="Ex.: 300" required></div>',
  );
  buffer.writeln('</div>');

  buffer.writeln(
    '<label for="dose_realizada">Quanto foi aplicado de verdade (opcional — deixe em branco se ainda vai aplicar)</label>'
    '<input id="dose_realizada" type="text" name="dose_realizada" placeholder="Ex.: 345">',
  );
  buffer.writeln('</div>');

  // Passo 3
  buffer.writeln('<div class="passo">');
  buffer.writeln('<h3>Passo 3 — Chuva, imprevisto e salvar</h3>');
  buffer.writeln('<div class="grid-2">');
  buffer.writeln(
    '<div><label for="horas_chuva">Horas até chover (deixe vazio se não choveu)</label>'
    '<input id="horas_chuva" type="text" name="horas_chuva" placeholder="Ex.: 2,5"></div>',
  );
  buffer.writeln(
    '<div><label for="motivo">Algum imprevisto para reaplicar?</label>',
  );
  buffer.writeln('<select id="motivo" name="motivo">');
  buffer.writeln('<option value="">Nenhum</option>');
  for (final m in MotivoReaplicacao.values) {
    buffer.writeln('<option value="${m.codigo}">${_esc(m.texto)}</option>');
  }
  buffer.writeln('</select></div>');
  buffer.writeln('</div>');

  buffer.writeln(
    '<label for="observacao">Observação (opcional)</label>'
    '<input id="observacao" type="text" name="observacao" placeholder="Ex.: Aplicado na parte da manhã">',
  );
  buffer.writeln('</div>');

  buffer.writeln(
    '<button type="submit" class="btn">Salvar Aplicação e Calcular</button>',
  );
  buffer.writeln('</form></div>');
}

void _renderizarAbaEstoque(StringBuffer buffer, DadosTelaPainel dados) {
  final estoque = dados.estoque!;

  buffer.writeln('<div class="cartao">');
  buffer.writeln('<h2>Registrar Entrada Física no Galpão</h2>');
  if (dados.insumos.isEmpty) {
    buffer.writeln(
      '<p>Cadastre um produto na aba 6 antes de anotar entrada.</p>',
    );
  } else {
    buffer.writeln('<form method="post" action="/acao/entrada-estoque">');
    buffer.writeln('<div class="grid-2">');
    buffer.writeln('<div><label for="est_insumo">Produto</label>');
    buffer.writeln('<select id="est_insumo" name="insumo_id" required>');
    for (final ins in dados.insumos) {
      buffer.writeln(
        '<option value="${ins.id}">${_esc(descreverInsumo(ins))}</option>',
      );
    }
    buffer.writeln('</select></div>');
    buffer.writeln('<div><label for="est_qtd">Quantidade que chegou</label>');
    buffer.writeln(
      '<input id="est_qtd" type="text" name="quantidade" placeholder="Ex.: 20" required></div>',
    );
    buffer.writeln('</div>');

    buffer.writeln('<div class="grid-2">');
    buffer.writeln('<div><label for="est_un">Unidade</label>');
    buffer.writeln('<select id="est_un" name="unidade">');
    for (final u in const ['L', 'mL', 'kg', 'g', 'ton']) {
      buffer.writeln('<option value="$u">$u</option>');
    }
    buffer.writeln('</select></div>');
    buffer.writeln('<div><label for="est_obs">Observação (opcional)</label>');
    buffer.writeln(
      '<input id="est_obs" type="text" name="observacao" placeholder="Ex.: Conferência do galpão"></div>',
    );
    buffer.writeln('</div>');
    buffer.writeln(
      '<button type="submit" class="btn">Anotar Entrada no Galpão</button>',
    );
    buffer.writeln('</form>');
  }
  buffer.writeln('</div>');

  buffer.writeln('<div class="cartao">');
  buffer.writeln('<h2>Saldo Atual dos Produtos no Galpão</h2>');
  if (!estoque.incluiEntradasBanco) {
    buffer.writeln(
      '<p class="dica">No modo local (sem AWS), aparecem as entradas anotadas acima nesta sessão e os consumos das aplicações.</p>',
    );
  }
  if (estoque.itens.isEmpty) {
    buffer.writeln('<p>Nenhum produto cadastrado ainda.</p></div>');
    return;
  }

  buffer.writeln('<div class="tabela-scroll"><table><thead><tr>');
  buffer.writeln(
    '<th>Produto</th><th>Situação</th><th>Entrou</th><th>Aplicado</th>',
  );
  buffer.writeln(
    '<th>Planejado</th><th>Saldo Atual</th><th>Sugestão Repor</th>',
  );
  buffer.writeln('</tr></thead><tbody>');

  for (final item in estoque.itens) {
    final tagClasse = switch (item.situacao) {
      SituacaoEstoque.disponivel => 'tag-ok',
      SituacaoEstoque.estoqueBaixo => 'tag-alerta',
      SituacaoEstoque.faltaRepor => 'tag-critico',
      SituacaoEstoque.semEntradaInformada => 'tag-alerta',
    };
    final u = item.medida;
    buffer.writeln('<tr>');
    buffer.writeln(
      '<td><strong>${_esc(item.insumo.nome)}</strong><br><span class="dica">${_esc(item.insumo.tipo)}</span></td>',
    );
    buffer.writeln(
      '<td><span class="tag $tagClasse">${_esc(item.situacao.texto)}</span></td>',
    );
    if (item.unidadeBase == null) {
      buffer.writeln(
        '<td colspan="5">Sem movimentação na base L ou kg'
        '${item.entradasNaoConvertidas > 0 ? ' (há ${formatarCompacto(item.entradasNaoConvertidas)} em unidade sem conversão direta)' : ''}'
        '</td>',
      );
    } else {
      buffer.writeln('<td>${formatarNumero(item.entradasFisicas)} $u</td>');
      buffer.writeln('<td>${formatarNumero(item.consumoAplicado)} $u</td>');
      buffer.writeln('<td>${formatarNumero(item.reservadoPendente)} $u</td>');
      buffer.writeln(
        '<td><strong>${formatarNumero(item.saldoAtual)} $u</strong></td>',
      );
      buffer.writeln(
        '<td>${item.sugestaoReposicao > 0 ? '${formatarNumero(item.sugestaoReposicao)} $u' : '-'}</td>',
      );
    }
    buffer.writeln('</tr>');
  }
  buffer.writeln('</tbody></table></div></div>');
}

void _renderizarAbaConsumo(StringBuffer buffer, DadosTelaPainel dados) {
  final itens = dados.consumoTalhaoSafra!;

  buffer.writeln('<div class="cartao">');
  buffer.writeln('<h2>Consumo por Talhão e Safra Cafeeira</h2>');
  buffer.writeln('<form method="get" action="/">');
  buffer.writeln('<input type="hidden" name="aba" value="consumo">');
  buffer.writeln('<div class="grid-2">');

  buffer.writeln('<div><label for="f_safra">Safra</label>');
  buffer.writeln('<select id="f_safra" name="safra">');
  buffer.writeln('<option value="">Todas as safras</option>');
  for (final s in dados.safras) {
    final sel = s == dados.filtroSafra ? ' selected' : '';
    buffer.writeln('<option value="${_esc(s)}"$sel>${_esc(s)}</option>');
  }
  buffer.writeln('</select></div>');

  buffer.writeln('<div><label for="f_area">Área da fazenda</label>');
  buffer.writeln('<select id="f_area" name="area_id">');
  buffer.writeln('<option value="">Todas as áreas</option>');
  for (final a in dados.areas) {
    final sel = a.id == dados.filtroAreaId ? ' selected' : '';
    buffer.writeln('<option value="${a.id}"$sel>${_esc(a.nome)}</option>');
  }
  buffer.writeln('</select></div>');
  buffer.writeln('</div>');
  buffer.writeln(
    '<button type="submit" class="btn btn-secundario">Filtrar Consumo</button>',
  );
  buffer.writeln('</form></div>');

  buffer.writeln('<div class="cartao">');
  if (itens.isEmpty) {
    buffer.writeln(
      '<p>Nenhuma aplicação encontrada para esse filtro.</p></div>',
    );
    return;
  }

  buffer.writeln('<div class="tabela-scroll"><table><thead><tr>');
  buffer.writeln('<th>Safra</th><th>Talhão</th><th>Aplicações</th>');
  buffer.writeln(
    '<th>Líquidos (Aplicado / Média)</th><th>Sólidos (Aplicado / Média)</th>',
  );
  buffer.writeln('<th>Produtos usados</th>');
  buffer.writeln('</tr></thead><tbody>');

  for (final c in itens) {
    final produtosTexto = [
      for (final ins in c.insumos)
        '${ins.insumo.nome}: ${formatarNumero(ins.quantidadeAplicada, 3)} ${ins.unidade.texto.split('/').first}',
    ].join('<br>');

    buffer.writeln('<tr>');
    buffer.writeln('<td><strong>${_esc(c.safra)}</strong></td>');
    buffer.writeln(
      '<td><strong>${_esc(c.talhao.area.nome)} / ${_esc(c.talhao.nome)}</strong><br><span class="dica">${formatarNumero(c.talhao.hectares)} ha</span></td>',
    );
    buffer.writeln('<td>${c.quantidadeAplicacoes}</td>');
    buffer.writeln(
      '<td>${formatarNumero(c.totalAplicadoLitros, 3)} L<br><span class="dica">${formatarNumero(c.mediaLitrosPorHa, 3)} L/ha</span></td>',
    );
    buffer.writeln(
      '<td>${formatarNumero(c.totalAplicadoKg, 3)} kg<br><span class="dica">${formatarNumero(c.mediaKgPorHa, 3)} kg/ha</span></td>',
    );
    buffer.writeln('<td>$produtosTexto</td>');
    buffer.writeln('</tr>');
  }
  buffer.writeln('</tbody></table></div></div>');
}

void _renderizarAbaDesperdicio(StringBuffer buffer, DadosTelaPainel dados) {
  final rel = dados.desperdicio!;

  buffer.writeln('<div class="cartao">');
  buffer.writeln('<h2>Resumo de Desperdício e Alertas</h2>');
  buffer.writeln('<form method="get" action="/">');
  buffer.writeln('<input type="hidden" name="aba" value="desperdicio">');
  buffer.writeln('<label for="d_safra">Filtrar por safra</label>');
  buffer.writeln('<select id="d_safra" name="safra">');
  buffer.writeln('<option value="">Todas as safras</option>');
  for (final s in dados.safras) {
    final sel = s == dados.filtroSafra ? ' selected' : '';
    buffer.writeln('<option value="${_esc(s)}"$sel>${_esc(s)}</option>');
  }
  buffer.writeln('</select>');
  buffer.writeln(
    '<button type="submit" class="btn btn-secundario">Atualizar Visão</button>',
  );
  buffer.writeln('</form></div>');

  if (rel.totaisGerais.isEmpty && rel.reaplicacoesPorImprevisto.isEmpty) {
    buffer.writeln(
      '<div class="cartao"><p>Ainda não há aplicações com dose realizada informada para medir desperdício.</p></div>',
    );
    return;
  }

  if (rel.totaisGerais.isNotEmpty) {
    buffer.writeln('<div class="grid-cards">');
    for (final t in rel.totaisGerais.values) {
      final u = t.unidade.split('/').first;
      buffer.writeln('''
      <div class="indicador">
        <div class="rotulo">Desperdício em ${t.unidade}</div>
        <div class="valor">${formatarNumero(t.volumeDesperdicado, 3)} $u</div>
        <div class="dica">${formatarNumero(t.percentual, 1)}% acima do previsto (aplicado ${formatarNumero(t.totalRealizado, 3)} $u)</div>
      </div>
''');
    }
    buffer.writeln('</div>');
  }

  if (rel.porInsumo.isNotEmpty) {
    buffer.writeln(
      '<div class="cartao"><h3>Por Produto (Insumo)</h3><div class="tabela-scroll"><table><thead><tr>',
    );
    buffer.writeln(
      '<th>Produto</th><th>Previsto</th><th>Aplicado</th><th>Desperdiçado</th><th>%</th><th>Alertas</th>',
    );
    buffer.writeln('</tr></thead><tbody>');
    for (final d in rel.porInsumo) {
      final u = d.unidade.texto.split('/').first;
      buffer.writeln('<tr>');
      buffer.writeln('<td><strong>${_esc(d.insumo.nome)}</strong></td>');
      buffer.writeln('<td>${formatarNumero(d.previsto, 3)} $u</td>');
      buffer.writeln('<td>${formatarNumero(d.realizado, 3)} $u</td>');
      buffer.writeln(
        '<td><strong>${formatarNumero(d.desperdicado, 3)} $u</strong></td>',
      );
      buffer.writeln('<td>${formatarNumero(d.percentual, 1)}%</td>');
      buffer.writeln(
        '<td>Crítico: ${d.ocorrenciasCriticas} | Atenção: ${d.ocorrenciasAtencao}</td>',
      );
      buffer.writeln('</tr>');
    }
    buffer.writeln('</tbody></table></div></div>');
  }

  if (rel.porEquipamento.isNotEmpty ||
      rel.reaplicacoesPorImprevisto.isNotEmpty) {
    buffer.writeln('<div class="grid-2">');
    if (rel.porEquipamento.isNotEmpty) {
      buffer.writeln('<div class="cartao"><h3>Por Equipamento</h3><ul>');
      for (final eq in rel.porEquipamento) {
        buffer.writeln(
          '<li><strong>${_esc(eq.tipo)}</strong> (${eq.aplicacoes} aplic.): '
          '${formatarNumero(eq.desperdicadoLitros, 3)} L | '
          '${formatarNumero(eq.desperdicadoKg, 3)} kg</li>',
        );
      }
      buffer.writeln('</ul></div>');
    }
    if (rel.reaplicacoesPorImprevisto.isNotEmpty) {
      buffer.writeln(
        '<div class="cartao"><h3>Reaplicações por Imprevisto</h3><ul>',
      );
      for (final m in MotivoReaplicacao.values) {
        final qtd = rel.reaplicacoesPorImprevisto[m];
        if (qtd != null && qtd > 0) {
          buffer.writeln('<li><strong>${_esc(m.texto)}</strong>: $qtd</li>');
        }
      }
      buffer.writeln('</ul></div>');
    }
    buffer.writeln('</div>');
  }
}

void _renderizarAbaHistorico(StringBuffer buffer, DadosTelaPainel dados) {
  final hist = dados.historico!;

  buffer.writeln('<div class="cartao">');
  buffer.writeln('<h2>Histórico de Aplicações</h2>');
  buffer.writeln('<form method="get" action="/">');
  buffer.writeln('<input type="hidden" name="aba" value="historico">');
  buffer.writeln('<div class="grid-2">');

  buffer.writeln(
    '<div><label for="h_safra">Safra</label><select id="h_safra" name="safra">',
  );
  buffer.writeln('<option value="">Todas</option>');
  for (final s in dados.safras) {
    final sel = s == dados.filtroSafra ? ' selected' : '';
    buffer.writeln('<option value="${_esc(s)}"$sel>${_esc(s)}</option>');
  }
  buffer.writeln('</select></div>');

  buffer.writeln(
    '<div><label for="h_talhao">Talhão</label><select id="h_talhao" name="talhao_id">',
  );
  buffer.writeln('<option value="">Todos</option>');
  for (final t in dados.talhoes) {
    final sel = t.id == dados.filtroTalhaoId ? ' selected' : '';
    buffer.writeln(
      '<option value="${t.id}"$sel>${_esc(descreverTalhao(t))}</option>',
    );
  }
  buffer.writeln('</select></div>');
  buffer.writeln('</div>');

  buffer.writeln('<div class="grid-2">');
  buffer.writeln(
    '<div><label for="h_insumo">Produto</label><select id="h_insumo" name="insumo_id">',
  );
  buffer.writeln('<option value="">Todos</option>');
  for (final i in dados.insumos) {
    final sel = i.id == dados.filtroInsumoId ? ' selected' : '';
    buffer.writeln('<option value="${i.id}"$sel>${_esc(i.nome)}</option>');
  }
  buffer.writeln('</select></div>');

  final checked = dados.filtroApenasAlertas ? ' checked' : '';
  buffer.writeln('''
  <div style="display:flex;align-items:flex-end;">
    <label class="check-grande" style="width:100%;">
      <input type="checkbox" name="alertas" value="1"$checked>
      <span>Mostrar só aplicações com alerta</span>
    </label>
  </div>
''');
  buffer.writeln('</div>');
  buffer.writeln(
    '<button type="submit" class="btn btn-secundario">Filtrar Histórico</button>',
  );
  buffer.writeln('</form></div>');

  buffer.writeln('<div class="cartao">');
  if (hist.aplicacoes.isEmpty) {
    buffer.writeln('<p>Nenhuma aplicação encontrada para esse filtro.</p>');
  } else {
    for (final item in hist.aplicacoes) {
      final app = item.aplicacao;
      buffer.writeln(
        '<div style="border-bottom:1px solid var(--borda);padding:12px 0;">',
      );
      buffer.writeln(
        '<div><strong>#${app.id} — ${formatarData(app.data)} (Safra ${_esc(item.safra)})</strong> | '
        '${_esc(app.operacao.descricao)} | ${_esc(app.aplicador.descreverCapacidade())}</div>',
      );
      buffer.writeln(
        '<div class="dica">Talhões: ${_esc(app.talhoes.map((t) => t.nome).join(', '))} (${formatarNumero(app.areaTotalHa)} ha)</div>',
      );
      if (item.precisaReaplicar) {
        buffer.writeln('<span class="tag tag-critico">REAPLICAR</span> ');
      }
      if (item.temSobredose) {
        buffer.writeln('<span class="tag tag-alerta">SOBREDOSE</span> ');
      }
      if (item.temDosePendente) {
        buffer.writeln(
          '<span class="tag tag-alerta">FALTA DOSE REALIZADA</span> ',
        );
      }
      if (!item.precisaReaplicar &&
          !item.temSobredose &&
          !item.temDosePendente) {
        buffer.writeln('<span class="tag tag-ok">OK</span>');
      }

      buffer.writeln('<ul>');
      for (final ins in app.insumos) {
        final u = ins.unidade.texto;
        final real = ins.doseRealizada;
        if (real == null) {
          buffer.writeln(
            '<li><strong>${_esc(ins.insumo.nome)}</strong>: previsto ${formatarCompacto(ins.dosePrevista)} $u — <em>ainda não aplicada</em>'
            '<form method="post" action="/acao/informar-dose" style="margin-top:6px;display:flex;gap:8px;flex-wrap:wrap;align-items:center;">'
            '<input type="hidden" name="aplicacao_id" value="${app.id}">'
            '<input type="hidden" name="insumo_id" value="${ins.insumo.id}">'
            '<input type="text" name="dose_realizada" placeholder="Dose aplicada ($u)" style="max-width:220px;min-height:42px;" required>'
            '<button type="submit" class="btn btn-pequeno">Anotar Dose Aplicada</button>'
            '</form></li>',
          );
        } else {
          buffer.writeln(
            '<li><strong>${_esc(ins.insumo.nome)}</strong>: previsto ${formatarCompacto(ins.dosePrevista)} $u | aplicado ${formatarCompacto(real)} $u</li>',
          );
        }
      }
      buffer.writeln('</ul></div>');
    }
  }
  buffer.writeln('</div>');

  if (hist.auditoria.isNotEmpty) {
    buffer.writeln(
      '<div class="cartao"><h3>Trilha de Auditoria (Alterações Recentes)</h3><ul>',
    );
    for (final ev in hist.auditoria.take(15)) {
      buffer.writeln(
        '<li>${formatarData(ev.dataHora)} — <strong>[${_esc(ev.acao)}]</strong> ${_esc(ev.resumo)} <span class="dica">(${_esc(ev.origem)})</span></li>',
      );
    }
    buffer.writeln('</ul></div>');
  }
}

void _renderizarAbaCadastros(StringBuffer buffer, DadosTelaPainel dados) {
  buffer.writeln('<div class="grid-2">');

  // Nova Área
  buffer.writeln('''
  <div class="cartao">
    <h3>1. Nova Área</h3>
    <form method="post" action="/acao/cadastro-area">
      <label for="c_area_nome">Nome da área</label>
      <input id="c_area_nome" type="text" name="nome" placeholder="Ex.: Sede" required>
      <button type="submit" class="btn">Cadastrar Área</button>
    </form>
  </div>
''');

  // Novo Talhão
  buffer.writeln('<div class="cartao"><h3>2. Novo Talhão</h3>');
  if (dados.areas.isEmpty) {
    buffer.writeln('<p>Cadastre uma área primeiro.</p>');
  } else {
    buffer.writeln('<form method="post" action="/acao/cadastro-talhao">');
    buffer.writeln(
      '<label for="c_tal_area">Área</label><select id="c_tal_area" name="area_id">',
    );
    for (final a in dados.areas) {
      buffer.writeln('<option value="${a.id}">${_esc(a.nome)}</option>');
    }
    buffer.writeln('</select>');
    buffer.writeln(
      '<label for="c_tal_nome">Nome do talhão</label><input id="c_tal_nome" type="text" name="nome" placeholder="Ex.: Chico1" required>',
    );
    buffer.writeln(
      '<label for="c_tal_ha">Tamanho em hectares</label><input id="c_tal_ha" type="text" name="hectares" placeholder="Ex.: 2,8" required>',
    );
    buffer.writeln(
      '<button type="submit" class="btn">Cadastrar Talhão</button></form>',
    );
  }
  buffer.writeln('</div>');

  // Novo Insumo
  buffer.writeln('''
  <div class="cartao">
    <h3>3. Novo Produto (Insumo)</h3>
    <form method="post" action="/acao/cadastro-insumo">
      <label for="c_ins_nome">Nome</label>
      <input id="c_ins_nome" type="text" name="nome" placeholder="Ex.: Orkestra SC" required>
      <label for="c_ins_tipo">Tipo</label>
      <input id="c_ins_tipo" type="text" name="tipo" placeholder="Ex.: Fungicida" required>
      <label for="c_ins_marca">Marca (opcional)</label>
      <input id="c_ins_marca" type="text" name="marca" placeholder="Ex.: BASF">
      <button type="submit" class="btn">Cadastrar Produto</button>
    </form>
  </div>
''');

  // Novo Aplicador
  buffer.writeln('''
  <div class="cartao">
    <h3>4. Novo Equipamento</h3>
    <form method="post" action="/acao/cadastro-aplicador">
      <label for="c_ap_tipo">Tipo</label>
      <select id="c_ap_tipo" name="tipo">
        <option value="trator">Trator</option>
        <option value="drone">Drone</option>
        <option value="bomba costal">Bomba costal</option>
      </select>
      <label for="c_ap_mod">Modelo / Identificação (opcional)</label>
      <input id="c_ap_mod" type="text" name="modelo" placeholder="Ex.: DJI T40">
      <label for="c_ap_l">Capacidade em litros por viagem (opcional)</label>
      <input id="c_ap_l" type="text" name="litros" placeholder="Ex.: 70">
      <label for="c_ap_kg">Capacidade em kg por viagem (opcional)</label>
      <input id="c_ap_kg" type="text" name="kg" placeholder="Ex.: 70">
      <button type="submit" class="btn">Cadastrar Equipamento</button>
    </form>
  </div>
''');

  // Nova Operação
  buffer.writeln('''
  <div class="cartao">
    <h3>5. Novo Trabalho (Operação)</h3>
    <form method="post" action="/acao/cadastro-operacao">
      <label for="c_op_desc">Descrição</label>
      <input id="c_op_desc" type="text" name="descricao" placeholder="Ex.: Pulverização" required>
      <button type="submit" class="btn">Cadastrar Operação</button>
    </form>
  </div>
''');

  buffer.writeln('</div>');
}
