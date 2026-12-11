/// A página do painel (HTML, CSS e JavaScript num arquivo só).
///
/// Fica dentro do código para o painel funcionar sem copiar arquivos: o
/// `dart run bin/painel.dart` já serve tudo. Toda conta é feita no servidor
/// (`servidor_painel.dart`); a página só pede os dados em JSON e desenha.
///
/// Fonte: Atkinson Hyperlegible, desenhada para leitura fácil por quem
/// enxerga pouco. Sem internet, o navegador usa a fonte do sistema.
library;

const String paginaDoPainel = r'''
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Compras da fazenda</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Atkinson+Hyperlegible:wght@400;700&display=swap" rel="stylesheet">
<style>
:root {
  --fundo: oklch(0.972 0.007 95);
  --papel: oklch(0.993 0.004 95);
  --tinta: oklch(0.25 0.025 55);
  --tinta2: oklch(0.46 0.02 60);
  --linha: oklch(0.885 0.012 90);
  --linha-forte: oklch(0.80 0.015 90);
  --folha: oklch(0.47 0.10 148);
  --folha-clara: oklch(0.93 0.035 148);
  --ambar: oklch(0.50 0.11 70);
  --ambar-claro: oklch(0.95 0.04 80);
  --cereja: oklch(0.50 0.15 28);
  --cereja-claro: oklch(0.95 0.03 28);
  --raio: 6px;
}
* { box-sizing: border-box; }
html { -webkit-text-size-adjust: 100%; }
body {
  margin: 0; background: var(--fundo); color: var(--tinta);
  font-family: "Atkinson Hyperlegible", system-ui, -apple-system, "Segoe UI", sans-serif;
  font-size: 18px; line-height: 1.5;
}
.num, td.v, .total-grande { font-variant-numeric: tabular-nums; }
a { color: var(--folha); }
:focus-visible { outline: 3px solid var(--folha); outline-offset: 2px; }
button, select, input, textarea { font: inherit; color: inherit; }

/* Cabeçalho */
header.topo {
  background: var(--papel); border-bottom: 1px solid var(--linha);
  padding: 1rem clamp(1rem, 3vw, 2.5rem) 0;
}
.linha-topo { display: flex; flex-wrap: wrap; gap: .75rem 2rem; align-items: end; justify-content: space-between; }
h1 { font-size: 1.6rem; margin: 0; line-height: 1.2; }
.voltar { margin: 0 0 .25rem; font-size: .95rem; }
.voltar a { display: inline-block; min-height: 44px; padding: .6rem 0; }
.origem { color: var(--tinta2); font-size: .95rem; margin: .15rem 0 0; }
.periodo { display: flex; flex-wrap: wrap; gap: .5rem; align-items: center; }
.periodo label { font-weight: 700; }
select, input[type=date], input[type=search], input[type=text] {
  min-height: 48px; padding: .4rem .7rem; border: 1px solid var(--linha-forte);
  border-radius: var(--raio); background: var(--papel); font-size: 18px; min-width: 0;
}
.datas { display: none; gap: .5rem; flex-wrap: wrap; align-items: center; }
.datas.aberto { display: flex; }

nav.abas {
  display: flex; gap: .25rem; margin-top: 1rem; overflow-x: auto; scrollbar-width: thin;
  -webkit-overflow-scrolling: touch;
}
@media (max-width: 760px) {
  nav.abas { -webkit-mask-image: linear-gradient(to right, #000 85%, transparent); mask-image: linear-gradient(to right, #000 85%, transparent); padding-right: 2rem; }
}
nav.abas a {
  flex: none; display: block; padding: .7rem 1rem; min-height: 48px;
  text-decoration: none; color: var(--tinta2); font-weight: 700;
  border-bottom: 4px solid transparent; white-space: nowrap;
}
nav.abas a[aria-current=page] { color: var(--tinta); border-bottom-color: var(--folha); }
@media (hover: hover) and (pointer: fine) {
  nav.abas a:hover { color: var(--tinta); background: var(--fundo); }
  button:hover { filter: brightness(0.96); }
}

main { padding: clamp(1rem, 3vw, 2.5rem); max-width: 1200px; }
h2 { font-size: 1.35rem; margin: 0 0 .25rem; }
h3 { font-size: 1.1rem; margin: 1.75rem 0 .5rem; }
.ajuda { color: var(--tinta2); margin: 0 0 1.25rem; max-width: 65ch; }

/* Resumo */
.cabeca-resumo { display: grid; grid-template-columns: minmax(0, 7fr) minmax(0, 5fr); gap: 2rem; align-items: end; }
.total-grande { font-size: clamp(2.8rem, 1.5rem + 5vw, 5.2rem); font-weight: 700; line-height: 1; letter-spacing: -0.02em; margin: .3rem 0 .5rem; }
.fatos { display: grid; grid-template-columns: auto 1fr; gap: .2rem 1rem; margin: 0; }
.fatos dt { color: var(--tinta2); }
.fatos dd { margin: 0; font-weight: 700; text-align: right; font-variant-numeric: tabular-nums; }
.regua { display: flex; align-items: end; gap: 3px; height: 110px; margin-top: 1.75rem; border-bottom: 1px solid var(--linha-forte); }
.regua div { flex: 1; background: var(--folha); min-height: 2px; border-radius: 2px 2px 0 0; }
.regua-rotulos { display: flex; justify-content: space-between; color: var(--tinta2); font-size: .85rem; }
.duas { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 22rem), 1fr)); gap: 0 2.5rem; }

/* Tabelas */
.tabela-rolagem { overflow-x: auto; border: 1px solid var(--linha); border-radius: var(--raio); background: var(--papel); }
table { border-collapse: collapse; width: 100%; }
th, td { padding: .55rem .75rem; text-align: left; border-bottom: 1px solid var(--linha); vertical-align: top; }
th { font-size: .9rem; color: var(--tinta2); font-weight: 700; background: var(--papel); position: sticky; top: 0; }
tr:last-child td { border-bottom: 0; }
td.v, th.v { text-align: right; white-space: nowrap; }
td.barra { width: 28%; min-width: 90px; }
.barra span { display: block; height: 14px; background: var(--folha); border-radius: 2px; }
.sub { color: var(--tinta2); font-size: .9rem; }
.sobe { color: var(--cereja); font-weight: 700; }
.desce { color: var(--folha); font-weight: 700; }
tr.clicavel { cursor: pointer; }
tr.aberta td { background: var(--folha-clara); }
tr.detalhe td { background: var(--fundo); padding: .25rem .75rem 1rem; }

/* Formulários e botões */
.busca { display: flex; gap: .5rem; flex-wrap: wrap; margin-bottom: 1rem; }
.busca input { flex: 1 1 16rem; }
button {
  min-height: 48px; padding: .5rem 1.1rem; border-radius: var(--raio);
  border: 1px solid var(--linha-forte); background: var(--papel); font-weight: 700; cursor: pointer;
  transition: transform 120ms cubic-bezier(0.23, 1, 0.32, 1);
}
button:active { transform: scale(0.97); }
button.principal { background: var(--folha); border-color: var(--folha); color: oklch(0.99 0.005 148); }
button.perigo { color: var(--cereja); border-color: var(--cereja); }
.lista-escolha { display: flex; flex-wrap: wrap; gap: .5rem; margin: 0 0 1rem; padding: 0; list-style: none; }
.lista-escolha button { font-weight: 400; }
.lista-escolha button[aria-pressed=true] { border-color: var(--folha); background: var(--folha-clara); font-weight: 700; }

.bloco { background: var(--papel); border: 1px solid var(--linha); border-radius: var(--raio); padding: 1.25rem; margin-bottom: 1.5rem; }
.bloco h3 { margin-top: 0; }
.arquivo { display: inline-flex; align-items: center; gap: .75rem; min-height: 48px; padding: .5rem 1.1rem; border: 2px dashed var(--linha-forte); border-radius: var(--raio); cursor: pointer; font-weight: 700; }
.arquivo input { position: absolute; opacity: 0; width: 1px; height: 1px; }
.arquivo:focus-within { outline: 3px solid var(--folha); outline-offset: 2px; }

.aviso { border-left: 4px solid var(--ambar); background: var(--ambar-claro); padding: .6rem .9rem; margin: .5rem 0; border-radius: 0 var(--raio) var(--raio) 0; }
.aviso.grave { border-color: var(--cereja); background: var(--cereja-claro); }
.ok { border-left: 4px solid var(--folha); background: var(--folha-clara); padding: .6rem .9rem; margin: .5rem 0; border-radius: 0 var(--raio) var(--raio) 0; }
.vazio { color: var(--tinta2); padding: 2rem 0; }
.nota-previa { border-top: 1px solid var(--linha); padding-top: 1rem; margin-top: 1rem; }
.nota-previa header { display: flex; flex-wrap: wrap; gap: .5rem 1.5rem; align-items: baseline; }
.nota-previa input[type=text] { width: 100%; min-height: 44px; font-size: 17px; }
.marcar { display: flex; gap: .6rem; align-items: center; font-weight: 700; margin: .75rem 0; min-height: 44px; }
.marcar input { width: 24px; height: 24px; }
.problemas li { margin-bottom: .35rem; }
details summary { cursor: pointer; min-height: 44px; display: flex; align-items: center; font-weight: 700; }

@media (max-width: 760px) {
  body { font-size: 17px; }
  .cabeca-resumo { grid-template-columns: 1fr; gap: 1rem; }
  td.barra { display: none; }
  .esconde-celular { display: none; }
}
@media (prefers-reduced-motion: reduce) { button { transition: none; } }
</style>
</head>
<body>
<header class="topo">
  <div class="linha-topo">
    <div>
      <p class="voltar" id="voltar" hidden><a href="/">‹ Voltar ao painel da fazenda</a></p>
      <h1>Compras da fazenda</h1>
      <p class="origem" id="origem">Carregando…</p>
    </div>
    <div class="periodo">
      <label for="periodo">Período</label>
      <select id="periodo">
        <option value="tudo">Tudo</option>
        <option value="ano">Este ano</option>
        <option value="anoPassado">Ano passado</option>
        <option value="doze">Últimos 12 meses</option>
        <option value="mes">Este mês</option>
        <option value="datas">Escolher datas…</option>
      </select>
      <span class="datas" id="datas">
        <input type="date" id="inicio" aria-label="Primeiro dia">
        <span>até</span>
        <input type="date" id="fim" aria-label="Último dia">
      </span>
    </div>
  </div>
  <nav class="abas" aria-label="Abas">
    <a href="#resumo">Resumo</a>
    <a href="#meses">Mês a mês</a>
    <a href="#tipo">Por tipo</a>
    <a href="#loja">Por loja</a>
    <a href="#produtos">Produtos</a>
    <a href="#preco">Preço de um produto</a>
    <a href="#notas">Notas fiscais</a>
    <a href="#procurar">Procurar</a>
    <a href="#importar">Importar</a>
    <a href="#conferir">Conferir erros</a>
  </nav>
</header>
<main id="conteudo" tabindex="-1"></main>

<script>
const $ = s => document.querySelector(s);
const brl = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });
const qtd = new Intl.NumberFormat('pt-BR', { maximumFractionDigits: 3 });
const pct = v => v.toLocaleString('pt-BR', { maximumFractionDigits: 1, minimumFractionDigits: 1 }) + '%';
const mudanca = v => {
  if (v == null) return '';
  if (Math.abs(v) < 0.05) return '<span class="sub">igual</span>';
  return `<span class="${v > 0 ? 'sobe' : 'desce'}">${v > 0 ? '+' : '−'}${pct(Math.abs(v))}</span>`;
};
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const dinheiro = v => v == null ? '—' : brl.format(v);
const iso = d => d.toISOString().slice(0, 10);

function periodo() {
  const hoje = new Date(), a = hoje.getFullYear(), m = hoje.getMonth();
  const loc = (y, mo, d) => iso(new Date(Date.UTC(y, mo, d)));
  switch ($('#periodo').value) {
    case 'ano': return { inicio: loc(a, 0, 1), fim: loc(a, 11, 31), nome: 'Ano de ' + a };
    case 'anoPassado': return { inicio: loc(a - 1, 0, 1), fim: loc(a - 1, 11, 31), nome: 'Ano de ' + (a - 1) };
    case 'doze': return { inicio: loc(a, m - 11, 1), fim: loc(a, m + 1, 0), nome: 'Últimos 12 meses' };
    case 'mes': return { inicio: loc(a, m, 1), fim: loc(a, m + 1, 0), nome: 'Este mês' };
    case 'datas': return { inicio: $('#inicio').value, fim: $('#fim').value };
    default: return {};
  }
}
async function api(caminho, extra = {}, corpo) {
  const p = new URLSearchParams({ ...periodo(), ...extra });
  for (const [k, v] of [...p]) if (!v) p.delete(k);
  const r = await fetch(caminho.replace(/^\//, '') + '?' + p, corpo === undefined ? {} : { method: 'POST', body: corpo });
  const j = await r.json();
  if (!r.ok) throw new Error(j.erro || 'Erro ' + r.status);
  return j;
}
const tela = html => { $('#conteudo').innerHTML = html; };
const erro = e => tela(`<div class="aviso grave">Não deu para carregar: ${esc(e.message)}. Confira se o programa ainda está aberto no terminal.</div>`);

function tabela(cols, linhas, vazio = 'Nenhuma compra neste período.') {
  if (!linhas.length) return `<p class="vazio">${vazio}</p>`;
  const th = cols.map(c => `<th class="${c.v ? 'v' : ''} ${c.cls || ''}">${esc(c.t)}</th>`).join('');
  const tr = linhas.map(l => `<tr ${l.attr || ''}>${cols.map((c, i) => `<td class="${c.v ? 'v' : ''} ${c.cls || ''}">${l.c[i]}</td>`).join('')}</tr>${l.depois || ''}`).join('');
  return `<div class="tabela-rolagem"><table><thead><tr>${th}</tr></thead><tbody>${tr}</tbody></table></div>`;
}
const barra = (v, max) => `<span style="width:${max > 0 ? Math.max(1, v / max * 100) : 0}%"></span>`;

function tabelaGrupos(grupos, titulo, extras = []) {
  const max = grupos.length ? grupos[0].total : 0;
  return tabela(
    [{ t: titulo }, { t: 'Gasto', v: 1 }, { t: '% do total', v: 1 }, ...extras.map(e => e.col), { t: '', cls: 'barra' }],
    grupos.map(g => ({ c: [esc(g.nome), dinheiro(g.total), pct(g.percentual), ...extras.map(e => e.val(g)), barra(g.total, max)] })),
  );
}

const linhaCompra = i => [
  esc(i.data ?? '—'),
  `${esc(i.produto)}<div class="sub">${esc([i.especie, i.descricao].filter(Boolean).join(' › '))}</div>`,
  i.quantidade == null ? '—' : `${qtd.format(i.quantidade)} ${esc(i.unidadeCurta)}`,
  `${esc(i.loja)}<div class="sub">${i.numeroNf ? 'NF ' + esc(i.numeroNf) : esc(i.origem)}</div>`,
  dinheiro(i.valorTotal),
];
const colsCompra = [{ t: 'Data' }, { t: 'Produto' }, { t: 'Quantidade', v: 1 }, { t: 'Loja' }, { t: 'Total', v: 1 }];

// ---------------- Abas ----------------
const abas = {
  async resumo() {
    const r = await api('/api/resumo');
    const meses = await api('/api/meses');
    const max = Math.max(0, ...meses.map(m => m.total));
    const regua = meses.length > 1 ? `
      <div class="regua" role="img" aria-label="Gasto por mês, de ${esc(meses[0].rotulo)} a ${esc(meses.at(-1).rotulo)}">
        ${meses.map(m => `<div title="${esc(m.rotulo)}: ${dinheiro(m.total)}" style="height:${max > 0 ? m.total / max * 100 : 0}%"></div>`).join('')}
      </div>
      <div class="regua-rotulos"><span>${esc(meses[0].rotulo)}</span><span><a href="#meses">ver mês a mês</a></span><span>${esc(meses.at(-1).rotulo)}</span></div>` : '';
    if (!r.linhas) {
      tela(`<h2>Resumo</h2>${r.totalDeCompras ? '<p class="vazio">Nenhuma compra neste período. Escolha outro período lá em cima.</p>'
        : '<p class="vazio">Ainda não há compras guardadas. Comece pela aba <a href="#importar">Importar</a>: traga a planilha do Google ou o XML de uma nota.</p>'}`);
      return;
    }
    tela(`
      <div class="cabeca-resumo">
        <div>
          <h2>Gasto total · ${esc(r.periodo)}</h2>
          <div class="total-grande">${dinheiro(r.total)}</div>
          <p class="ajuda">De ${esc(r.primeiraData)} a ${esc(r.ultimaData)}. Média de ${dinheiro(r.mediaPorMes)} por mês.</p>
        </div>
        <dl class="fatos">
          <dt>Notas fiscais</dt><dd>${r.notas}</dd>
          <dt>Produtos comprados</dt><dd>${r.linhas}</dd>
          <dt>Maior compra</dt><dd>${r.maiorCompra ? dinheiro(r.maiorCompra.valorTotal) : '—'}</dd>
          ${r.maiorCompra ? `<dt></dt><dd class="sub">${esc(r.maiorCompra.produto)}, ${esc(r.maiorCompra.loja)}</dd>` : ''}
        </dl>
      </div>
      ${regua}
      ${r.problemas ? `<div class="aviso">Há ${r.problemas} pontos para conferir nas compras (linhas repetidas, datas trocadas…). <a href="#conferir">Ver o que é</a>.</div>` : ''}
      <div class="duas">
        <section><h3>Onde mais se gastou</h3>${tabelaGrupos(r.especies, 'Espécie')}</section>
        <section><h3>Lojas com mais gasto</h3>${tabelaGrupos(r.lojas, 'Loja')}</section>
      </div>
      <h3>Últimas compras</h3>
      ${tabela(colsCompra, r.ultimas.map(i => ({ c: linhaCompra(i) })))}`);
  },

  async meses() {
    const meses = await api('/api/meses');
    const max = Math.max(0, ...meses.map(m => m.total));
    const total = meses.reduce((s, m) => s + m.total, 0);
    tela(`<h2>Gasto mês a mês</h2>
      <p class="ajuda">Soma do valor total das compras de cada mês. Meses sem compra aparecem zerados.</p>
      ${tabela([{ t: 'Mês' }, { t: 'Gasto', v: 1 }, { t: 'Compras', v: 1 }, { t: '', cls: 'barra' }],
        meses.map(m => ({ c: [esc(m.rotulo), dinheiro(m.total), m.compras, barra(m.total, max)] })))}
      ${meses.length ? `<p class="ajuda" style="margin-top:1rem">Total: <strong>${dinheiro(total)}</strong> em ${meses.length} meses.</p>` : ''}`);
  },

  async tipo() {
    const [esp, tipos] = await Promise.all([api('/api/grupos', { por: 'especie' }), api('/api/grupos', { por: 'tipo' })]);
    tela(`<h2>Gasto por tipo</h2>
      <p class="ajuda">Espécie é o grupo grande (Insumos, Carros, tratores…). Descrição é o tipo dentro dele (Herbicida, Gasolina…).</p>
      <h3>Por espécie</h3>${tabelaGrupos(esp, 'Espécie', [{ col: { t: 'Compras', v: 1, cls: 'esconde-celular' }, val: g => g.compras }])}
      <h3>Por espécie e descrição</h3>${tabelaGrupos(tipos, 'Espécie › descrição', [{ col: { t: 'Compras', v: 1, cls: 'esconde-celular' }, val: g => g.compras }])}`);
  },

  async loja() {
    const g = await api('/api/grupos', { por: 'loja' });
    tela(`<h2>Gasto por loja</h2><p class="ajuda">Quanto foi comprado em cada loja no período, e em quantas notas.</p>
      ${tabelaGrupos(g, 'Loja', [{ col: { t: 'Notas', v: 1, cls: 'esconde-celular' }, val: x => x.notas }])}`);
  },

  async produtos() {
    const g = await api('/api/grupos', { por: 'produto' });
    tela(`<h2>Produtos em que mais se gastou</h2><p class="ajuda">Clique em um produto para ver o histórico de preço.</p>
      ${tabela([{ t: 'Produto' }, { t: 'Gasto', v: 1 }, { t: 'Vezes', v: 1 }, { t: 'Quantidade', v: 1, cls: 'esconde-celular' }],
        g.map(x => ({ attr: `class="clicavel" data-produto="${esc(x.nome)}" tabindex="0"`, c: [esc(x.nome), dinheiro(x.total), x.compras, x.quantidade == null ? '—' : qtd.format(x.quantidade) + ' ' + esc(x.unidade)] })))}`);
    document.querySelectorAll('tr[data-produto]').forEach(tr => {
      const ir = () => { location.hash = 'preco=' + encodeURIComponent(tr.dataset.produto); };
      tr.onclick = ir; tr.onkeydown = e => { if (e.key === 'Enter') ir(); };
    });
  },

  async preco(arg) {
    tela(`<h2>Histórico de preço de um produto</h2>
      <p class="ajuda">Digite parte do nome. O preço é o total dividido pela quantidade (por litro, por kg ou por unidade), então dá para comparar embalagens de tamanhos diferentes.</p>
      <form class="busca" id="f"><input type="search" id="q" placeholder="Ex.: roçadeira, gasolina, verango" aria-label="Nome do produto" value="${esc(arg || '')}"><button class="principal">Procurar</button></form>
      <ul class="lista-escolha" id="achados"></ul><div id="hist"></div>`);
    const mostrar = async nome => {
      document.querySelectorAll('#achados button').forEach(b => b.setAttribute('aria-pressed', b.dataset.n === nome));
      const h = await api('/api/preco', { produto: nome });
      if (!h) { $('#hist').innerHTML = '<p class="vazio">Essas compras não têm quantidade e valor juntos.</p>'; return; }
      const v = h.variacaoTotal;
      $('#hist').innerHTML = `<h3>${esc(h.produto)}: preço por ${esc(h.unidade)}</h3>
        <dl class="fatos" style="max-width:26rem;margin-bottom:1rem">
          <dt>Menor</dt><dd>${dinheiro(h.menor)}</dd><dt>Maior</dt><dd>${dinheiro(h.maior)}</dd><dt>Médio</dt><dd>${dinheiro(h.medio)}</dd>
          ${v == null ? '' : `<dt>Da 1ª à última compra</dt><dd>${mudanca(v)}</dd>`}
        </dl>
        ${tabela([{ t: 'Data' }, { t: 'Loja' }, { t: 'Quantidade', v: 1 }, { t: 'Preço por ' + h.unidade, v: 1 }, { t: 'Mudança', v: 1 }],
          h.pontos.map(p => ({ c: [esc(p.data), esc(p.loja), qtd.format(p.quantidade) + ' ' + esc(p.unidadeCurta), dinheiro(p.preco),
            mudanca(p.variacao)] })))}`;
    };
    const buscar = async () => {
      const q = $('#q').value.trim();
      if (!q) return;
      const lista = await api('/api/produtos', { busca: q });
      $('#achados').innerHTML = lista.length ? lista.map(p => `<li><button type="button" data-n="${esc(p.nome)}" aria-pressed="false">${esc(p.nome)} <span class="sub">(${p.vezes})</span></button></li>`).join('')
        : `<li class="vazio">Nenhum produto com “${esc(q)}” no nome neste período.</li>`;
      document.querySelectorAll('#achados button').forEach(b => b.onclick = () => mostrar(b.dataset.n));
      const exato = lista.find(p => p.nome.toLowerCase() === q.toLowerCase());
      if (exato || lista.length === 1) mostrar((exato || lista[0]).nome);
      else $('#hist').innerHTML = '';
    };
    $('#f').onsubmit = e => { e.preventDefault(); buscar(); };
    if (arg) buscar();
    $('#q').focus();
  },

  async notas() {
    const notas = await api('/api/notas');
    tela(`<h2>Notas fiscais</h2><p class="ajuda">Uma linha por nota. Clique para ver os produtos.</p>
      ${tabela([{ t: 'Data' }, { t: 'Loja' }, { t: 'Número' }, { t: 'Produtos', v: 1 }, { t: 'Total', v: 1 }],
        notas.map((n, k) => ({ attr: `class="clicavel" data-k="${k}" tabindex="0" aria-expanded="false"`, c: [esc(n.data ?? '—'), esc(n.loja), esc(n.numero), n.itens.length, dinheiro(n.total)] })))}`);
    document.querySelectorAll('tr[data-k]').forEach(tr => {
      const abrir = () => {
        const prox = tr.nextElementSibling;
        if (prox && prox.classList.contains('detalhe')) { prox.remove(); tr.classList.remove('aberta'); tr.setAttribute('aria-expanded', 'false'); return; }
        const n = notas[tr.dataset.k];
        tr.classList.add('aberta'); tr.setAttribute('aria-expanded', 'true');
        tr.insertAdjacentHTML('afterend', `<tr class="detalhe"><td colspan="5">${n.itens.map(i =>
          `<div>${esc(i.produto)} · ${i.quantidade == null ? '' : qtd.format(i.quantidade) + ' ' + esc(i.unidadeCurta) + ' · '}<strong>${dinheiro(i.valorTotal)}</strong>${i.link.startsWith('http') ? ` · <a href="${esc(i.link)}" target="_blank" rel="noopener">abrir a nota</a>` : ''}</div>`).join('')}</td></tr>`);
      };
      tr.onclick = abrir; tr.onkeydown = e => { if (e.key === 'Enter') abrir(); };
    });
  },

  async procurar(arg) {
    tela(`<h2>Procurar compras</h2><p class="ajuda">Procure por produto, loja, tipo ou número da nota. Pode juntar palavras: “gasolina mathias”.</p>
      <form class="busca" id="f"><input type="search" id="q" aria-label="O que procurar" placeholder="Ex.: pneu, cooxupé, 433880" value="${esc(arg || '')}"><button class="principal">Procurar</button></form><div id="res"></div>`);
    const buscar = async () => {
      const q = $('#q').value.trim();
      if (!q) return;
      const itens = await api('/api/procurar', { q });
      const soma = itens.reduce((s, i) => s + (i.valorTotal || 0), 0);
      $('#res').innerHTML = (itens.length ? `<p><strong>${itens.length}</strong> compras, somando <strong>${dinheiro(soma)}</strong>.</p>` : '')
        + tabela(colsCompra, itens.map(i => ({ c: linhaCompra(i) })), `Nada encontrado com “${esc(q)}” neste período.`);
    };
    $('#f').onsubmit = e => { e.preventDefault(); buscar(); };
    if (arg) buscar();
    $('#q').focus();
  },

  async importar() {
    tela(`<h2>Importar compras</h2>
      <p class="ajuda">Três jeitos de trazer compras. Nada é gravado antes de você conferir e clicar em gravar.</p>
      <section class="bloco">
        <h3>1. Nota fiscal em XML</h3>
        <p class="ajuda">O arquivo .xml que a loja manda por e-mail. Pode escolher vários de uma vez.</p>
        <label class="arquivo">Escolher arquivos XML<input type="file" id="xml" accept=".xml,text/xml" multiple></label>
        <div id="previaXml"></div>
      </section>
      <section class="bloco">
        <h3>2. Planilha do Google (CSV)</h3>
        <p class="ajuda">No Google Sheets: Arquivo › Fazer download › Valores separados por vírgula (.csv). Depois escolha o arquivo aqui.</p>
        <label class="arquivo">Escolher arquivo CSV<input type="file" id="csv" accept=".csv,text/csv"></label>
        <div id="previaCsv"></div>
      </section>
      <section class="bloco">
        <h3>3. Levar de volta para a planilha</h3>
        <p class="ajuda">Baixa todas as compras no formato da planilha. No Google Sheets, importe numa cópia da planilha e confira antes de trocar a oficial.</p>
        <a href="api/exportar.csv" download><button type="button">Baixar CSV para a planilha</button></a>
      </section>`);
    $('#xml').onchange = async e => {
      const arquivos = await Promise.all([...e.target.files].map(async f => ({ nome: f.name, conteudo: await lerTexto(f) })));
      if (!arquivos.length) return;
      const notas = await api('/api/xml/previa', {}, JSON.stringify(arquivos));
      mostrarPreviaXml(notas);
    };
    $('#csv').onchange = async e => {
      const f = e.target.files[0];
      if (!f) return;
      const texto = await lerTexto(f);
      try {
        const p = await api('/api/planilha/previa', {}, texto);
        $('#previaCsv').innerHTML = `
          <dl class="fatos" style="max-width:28rem;margin-top:1rem">
            <dt>Compras lidas</dt><dd>${p.lidas}</dd><dt>Linhas vazias puladas</dt><dd>${p.vazias}</dd>
            <dt>Linhas repetidas (ficam de fora)</dt><dd>${p.repetidas}</dd><dt>Total da planilha</dt><dd>${dinheiro(p.total)}</dd>
            <dt>Ainda não guardadas aqui</dt><dd>${p.novas}</dd>
          </dl>
          ${p.avisos.length ? `<details><summary>${p.avisos.length} linhas com problema</summary><ul>${p.avisos.map(a => `<li>${esc(a)}</li>`).join('')}</ul></details>` : ''}
          <div class="busca" style="margin-top:1rem">
            <button class="principal" data-modo="acrescentar">Acrescentar só as ${p.novas} novas</button>
            ${p.jaGuardadas ? `<button class="perigo" data-modo="trocar">Trocar as ${p.jaGuardadas} guardadas pela planilha</button>` : ''}
          </div><div id="fimCsv"></div>`;
        document.querySelectorAll('#previaCsv button[data-modo]').forEach(b => b.onclick = async () => {
          if (b.dataset.modo === 'trocar' && b.dataset.certeza !== '1') { b.dataset.certeza = '1'; b.textContent = 'Clique de novo para confirmar a troca'; return; }
          const r = await api('/api/planilha/gravar', {}, JSON.stringify({ csv: texto, modo: b.dataset.modo }));
          $('#fimCsv').innerHTML = `<div class="ok">${r.gravadas} compras gravadas.</div>`;
          carregarOrigem();
        });
      } catch (err) { $('#previaCsv').innerHTML = `<div class="aviso grave">${esc(err.message)}</div>`; }
    };
  },

  async conferir() {
    const lista = await api('/api/conferencia');
    const grupos = {};
    lista.forEach(p => (grupos[p.titulo] ??= []).push(p));
    const dup = lista.filter(p => p.tipo === 'duplicada').length;
    tela(`<h2>Conferir erros</h2>
      <p class="ajuda">Problemas que já aconteceram na planilha. Os números entre [ ] identificam a compra. Esta aba olha todas as compras, não só o período.</p>
      ${!lista.length ? '<div class="ok">Nenhum problema encontrado.</div>' : Object.entries(grupos).map(([t, ps]) =>
        `<details ${ps[0].tipo === 'duplicada' || ps[0].tipo === 'dataDivergente' ? 'open' : ''}><summary>${esc(t)}: ${ps.length}</summary>
          <ul class="problemas">${ps.slice(0, 200).map(p => `<li>[${p.ids.join(', ')}] ${esc(p.detalhe)}</li>`).join('')}</ul></details>`).join('')}
      ${dup ? `<div class="busca" style="margin-top:1rem"><button class="perigo" id="apagar">Apagar as cópias repetidas (fica uma de cada)</button></div><div id="fim"></div>` : ''}`);
    if (dup) $('#apagar').onclick = async e => {
      const b = e.target;
      if (b.dataset.certeza !== '1') { b.dataset.certeza = '1'; b.textContent = 'Clique de novo para confirmar'; return; }
      const r = await api('/api/duplicadas/apagar', {}, '');
      $('#fim').innerHTML = `<div class="ok">${r.apagadas} cópias apagadas.</div>`;
    };
  },
};

async function lerTexto(arquivo) {
  const bytes = await arquivo.arrayBuffer();
  const inicio = new TextDecoder('latin1').decode(bytes.slice(0, 200));
  const latin = /encoding="(iso-8859-1|latin1|windows-1252)"/i.test(inicio);
  return new TextDecoder(latin ? 'windows-1252' : 'utf-8').decode(bytes);
}

function mostrarPreviaXml(notas) {
  const html = notas.map((n, k) => n.erro ? `<div class="aviso grave">${esc(n.arquivo)}: ${esc(n.erro)}</div>` : `
    <div class="nota-previa" data-k="${k}">
      <header><strong>NF ${esc(n.numero)} · ${esc(n.loja)}</strong><span>${esc(n.data ?? 'sem data')}</span><strong class="num">${dinheiro(n.valorNota)}</strong></header>
      ${n.jaExiste ? '<div class="aviso grave">Esta nota já está nas compras. Gravar de novo duplica o gasto.</div>' : ''}
      ${n.avisos.map(a => `<div class="aviso">${esc(a)}</div>`).join('')}
      ${tabela([{ t: 'Produto (pode mudar)' }, { t: 'Espécie' }, { t: 'Descrição' }, { t: 'Quantidade', v: 1 }, { t: 'Total', v: 1 }],
        n.linhas.map((l, j) => ({ c: [
          `<input type="text" data-j="${j}" data-campo="produto" value="${esc(l.produto)}" aria-label="Nome do produto"><div class="sub">Na nota: ${esc(l.original)}</div><div class="sub">${esc(l.fonte)}${l.observacoes.length ? ' · ' + esc(l.observacoes.join('; ')) : ''}</div>`,
          `<input type="text" data-j="${j}" data-campo="especie" value="${esc(l.especie)}" aria-label="Espécie">`,
          `<input type="text" data-j="${j}" data-campo="descricao" value="${esc(l.descricao)}" aria-label="Descrição">`,
          qtd.format(l.quantidade) + ' ' + esc(l.unidadeCurta), dinheiro(l.valorTotal)] })))}
      <label class="marcar"><input type="checkbox" class="gravar" ${n.jaExiste ? '' : 'checked'}> Gravar esta nota</label>
    </div>`).join('');
  $('#previaXml').innerHTML = html + (notas.some(n => !n.erro) ? `<div class="busca" style="margin-top:1rem"><button class="principal" id="gravarXml">Gravar as notas marcadas</button></div><div id="fimXml"></div>` : '');
  const botao = $('#gravarXml');
  if (!botao) return;
  botao.onclick = async () => {
    const linhas = [];
    document.querySelectorAll('.nota-previa').forEach(div => {
      if (!div.querySelector('.gravar').checked) return;
      const n = notas[div.dataset.k];
      n.linhas.forEach((l, j) => {
        const novo = { ...l };
        div.querySelectorAll(`input[data-j="${j}"]`).forEach(inp => { novo[inp.dataset.campo] = inp.value.trim(); });
        linhas.push(novo);
      });
    });
    if (!linhas.length) { $('#fimXml').innerHTML = '<div class="aviso">Nenhuma nota marcada.</div>'; return; }
    const r = await api('/api/xml/gravar', {}, JSON.stringify(linhas));
    $('#fimXml').innerHTML = `<div class="ok">${r.gravadas} produtos gravados. Veja no <a href="#resumo">Resumo</a>.</div>`;
    botao.disabled = true;
    carregarOrigem();
  };
}

async function carregarOrigem() {
  try {
    const r = await api('/api/resumo', {});
    $('#origem').textContent = `${r.totalDeCompras} compras guardadas · dados em ${r.origem}`;
  } catch (e) { $('#origem').textContent = 'Sem conexão com o programa.'; }
}

async function abrir() {
  const [nome, arg] = (location.hash.slice(1) || 'resumo').split('=');
  const aba = abas[nome] ? nome : 'resumo';
  document.querySelectorAll('nav.abas a').forEach(a => {
    const atual = a.getAttribute('href') === '#' + aba;
    a.setAttribute('aria-current', atual ? 'page' : 'false');
    if (atual) a.scrollIntoView({ block: 'nearest', inline: 'nearest' });
  });
  try { await abas[aba](arg ? decodeURIComponent(arg) : ''); } catch (e) { erro(e); }
}
$('#periodo').onchange = () => { $('#datas').classList.toggle('aberto', $('#periodo').value === 'datas'); if ($('#periodo').value !== 'datas') abrir(); };
$('#inicio').onchange = $('#fim').onchange = () => { if ($('#inicio').value && $('#fim').value) abrir(); };
addEventListener('hashchange', abrir);
if (location.pathname.startsWith('/compras')) $('#voltar').hidden = false;
carregarOrigem();
abrir();
</script>
</body>
</html>
''';
