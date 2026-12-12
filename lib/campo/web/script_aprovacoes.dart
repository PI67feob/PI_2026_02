/// Comportamento da tela de aprovações: login do administrador, fila,
/// correção, aprovar e recusar.
///
/// Todo texto que veio de fora entra na página por `textContent`, nunca por
/// `innerHTML`.
const scriptAprovacoes = r'''
'use strict';

const $ = (id) => document.getElementById(id);
let cadastro = null;

function mensagem(texto, tipo) {
  const m = $('mensagem');
  m.textContent = texto;
  m.className = 'mensagem' + (tipo ? ' mensagem--' + tipo : '');
  m.hidden = !texto;
  if (texto) window.scrollTo(0, 0);
}

async function api(metodo, caminho, dados) {
  const opcoes = { method: metodo, credentials: 'same-origin', headers: {} };
  if (dados !== undefined) {
    opcoes.headers['Content-Type'] = 'application/json';
    opcoes.body = JSON.stringify(dados);
  }
  const r = await fetch(caminho, opcoes);
  let corpo = null;
  try { corpo = await r.json(); } catch (e) { corpo = null; }
  return { status: r.status, corpo: corpo };
}

function mostrarTela(id) {
  for (const t of document.querySelectorAll('.tela')) t.hidden = t.id !== id;
}

function numero(texto) {
  const t = String(texto ?? '').trim().replace(',', '.');
  return t === '' ? null : Number(t);
}

function formatar(n, casas) {
  if (n === null || n === undefined) return '';
  return Number(n).toLocaleString('pt-BR', { maximumFractionDigits: casas ?? 3 });
}

function nomeDe(lista, id) {
  const achado = (lista || []).find((x) => x.id === id);
  return achado ? achado.nome : '#' + id;
}

// ---------------- Entrar ----------------

async function mostrarEntrar() {
  mostrarTela('tela-entrar');
  $('nome-usuario').hidden = true;
  const r = await api('GET', '/api/pessoas');
  const admins = (r.corpo || []).filter((p) => p.papel === 'administrador');
  const select = $('admin');
  select.replaceChildren();
  for (const p of admins) {
    const o = document.createElement('option');
    o.value = String(p.id);
    o.textContent = p.nome;
    select.appendChild(o);
  }
  if (!admins.length) {
    mensagem('Nenhum administrador cadastrado. Crie com: dart run bin/campo.dart --novo-usuario', 'erro');
  }
}

async function entrar(evento) {
  evento.preventDefault();
  const r = await api('POST', '/api/entrar', {
    usuarioId: Number($('admin').value),
    segredo: $('senha').value,
  });
  $('senha').value = '';
  if (r.status !== 200) {
    mensagem((r.corpo && r.corpo.erro) || 'Não deu para entrar.', 'erro');
    return;
  }
  if (r.corpo.papel !== 'administrador') {
    await api('POST', '/api/sair', {});
    mensagem('Esta tela é só para administrador.', 'erro');
    return;
  }
  mensagem('');
  await iniciarLogado(r.corpo);
}

async function sair() {
  await api('POST', '/api/sair', {});
  mostrarEntrar();
}

// ---------------- Fila ----------------

async function carregarFila() {
  const r = await api('GET', '/api/admin/lancamentos?situacao=' + $('filtro').value);
  if (r.status === 401 || r.status === 403) {
    mostrarEntrar();
    return;
  }
  if (r.status !== 200) {
    mensagem((r.corpo && r.corpo.erro) || 'Erro ao carregar a fila.', 'erro');
    return;
  }
  mostrarAlertas();
  const lista = $('lista');
  lista.replaceChildren();
  $('resumo-fila').textContent = r.corpo.length + ' lançamento(s)';
  for (const l of r.corpo) lista.appendChild(cartao(l));
}

async function mostrarAlertas() {
  const r = await api('GET', '/api/admin/alertas');
  const alertas = r.status === 200 ? r.corpo : [];
  const caixa = $('alertas');
  caixa.hidden = !alertas.length;
  caixa.textContent = alertas.map((u) => u.travado
    ? u.nome + ': travado por PIN errado. Troque o PIN com: dart run bin/campo.dart --usuarios'
    : u.nome + ': ' + u.bloqueios + ' bloqueios seguidos por PIN errado (alguém pode estar tentando adivinhar).'
  ).join(' ');
}

function dado(dl, rotulo, valor) {
  if (valor === null || valor === undefined || valor === '') return;
  const dt = document.createElement('dt');
  dt.textContent = rotulo;
  const dd = document.createElement('dd');
  dd.textContent = valor;
  dl.append(dt, dd);
}

function cartao(l) {
  const no = $('modelo-cartao').content.firstElementChild.cloneNode(true);
  no.classList.add('cartao--' + l.situacao);
  no.querySelector('.cartao__titulo').textContent =
    '#' + l.id + ' - ' + l.data.split('-').reverse().join('/') + ' - ' + (l.autor || '');
  no.querySelector('.cartao__situacao').textContent = l.situacao;

  const dl = no.querySelector('.cartao__dados');
  dado(dl, 'Talhões', l.talhaoIds.map((id) => nomeDe(cadastro.talhoes, id)).join(', ') +
    ' (' + formatar(l.sugestao.areaTotalHa, 2) + ' ha)');
  dado(dl, 'Trabalho', nomeDe(cadastro.operacoes, l.operacaoId));
  dado(dl, 'Equipamento', nomeDe(cadastro.aplicadores, l.aplicadorId));
  dado(dl, 'Produtos', l.itens.map((i) =>
    (i.insumoId ? nomeDe(cadastro.insumos, i.insumoId) : i.produtoOutro + ' (fora do cadastro)') +
    ': ' + formatar(i.quantidade) + ' ' + i.unidade).join('; '));
  dado(dl, 'Tanques', l.tanques === null ? null : formatar(l.tanques));
  dado(dl, 'Chuva', l.horasAteChuva === null ? 'não choveu' : formatar(l.horasAteChuva) + ' h depois');
  dado(dl, 'Observação', l.observacao);
  dado(dl, 'Enviado em', new Date(l.enviadoEm).toLocaleString('pt-BR'));
  dado(dl, 'Motivo da recusa', l.motivoRecusa);
  dado(dl, 'Aplicação criada', l.aplicacaoId ? '#' + l.aplicacaoId : null);

  if (l.situacao === 'pendente') montarDecisao(no, l);
  return no;
}

function montarDecisao(no, l) {
  const form = no.querySelector('.cartao__decisao');
  form.hidden = false;

  const talhoes = no.querySelector('.cartao__talhoes');
  for (const t of cadastro.talhoes) {
    const rotulo = document.createElement('label');
    rotulo.className = 'marcar';
    const c = document.createElement('input');
    c.type = 'checkbox';
    c.value = String(t.id);
    c.checked = l.talhaoIds.includes(t.id);
    const s = document.createElement('span');
    s.textContent = t.nome + ' (' + formatar(t.hectares, 2) + ' ha)';
    rotulo.append(c, s);
    talhoes.appendChild(rotulo);
  }

  const corpo = no.querySelector('.cartao__produtos');
  l.itens.forEach((item, i) => {
    const tr = document.createElement('tr');
    tr.className = 'linha-produto';
    const select = document.createElement('select');
    select.className = 'campo-form__entrada linha-produto__insumo';
    const vazio = document.createElement('option');
    vazio.value = '';
    vazio.textContent = item.produtoOutro ? 'Escolha (veio: ' + item.produtoOutro + ')' : 'Escolha';
    select.appendChild(vazio);
    for (const ins of cadastro.insumos) {
      const o = document.createElement('option');
      o.value = String(ins.id);
      o.textContent = ins.nome;
      o.selected = ins.id === item.insumoId;
      select.appendChild(o);
    }
    const qtd = entrada('linha-produto__qtd', formatar(item.quantidade));
    const unidade = document.createElement('select');
    unidade.className = 'campo-form__entrada linha-produto__unidade';
    for (const u of cadastro.unidades) {
      const o = document.createElement('option');
      o.value = u;
      o.textContent = u;
      o.selected = u === item.unidade;
      unidade.appendChild(o);
    }
    const dose = document.createElement('span');
    dose.className = 'linha-produto__dose';
    const d = l.sugestao.doses[i];
    dose.textContent = formatar(d.dosePorHa) + ' ' + d.unidade;
    const prevista = entrada('linha-produto__prevista', '');
    prevista.placeholder = 'igual à aplicada';
    for (const campo of [select, qtd, unidade, dose, prevista]) {
      const td = document.createElement('td');
      td.appendChild(campo);
      tr.appendChild(td);
    }
    corpo.appendChild(tr);
  });

  no.querySelector('.cartao__taxa').value =
    l.sugestao.taxaSugerida ? formatar(l.sugestao.taxaSugerida, 1) : '';

  const reconferir = async () => {
    let correcao;
    try { correcao = lerCorrecao(no); } catch (e) { return; }
    const r = await api('POST', '/api/admin/lancamentos/' + l.id + '/conferir', { correcao: correcao });
    if (r.status !== 200) return;
    const linhas = no.querySelectorAll('.linha-produto');
    r.corpo.doses.forEach((d, i) => {
      if (linhas[i]) linhas[i].querySelector('.linha-produto__dose').textContent =
        formatar(d.dosePorHa) + ' ' + d.unidade;
    });
  };
  form.addEventListener('change', reconferir);

  form.addEventListener('submit', (e) => { e.preventDefault(); aprovar(no, l); });
  no.querySelector('.cartao__recusar').addEventListener('click', () => recusar(no, l));
}

function entrada(classe, valor) {
  const i = document.createElement('input');
  i.type = 'text';
  i.inputMode = 'decimal';
  i.className = 'campo-form__entrada ' + classe;
  i.value = valor;
  return i;
}

function lerCorrecao(no) {
  const talhaoIds = Array.from(
    no.querySelectorAll('.cartao__talhoes input:checked'),
    (c) => Number(c.value),
  );
  if (!talhaoIds.length) throw new Error('Marque pelo menos um talhão.');
  const itens = [];
  for (const tr of no.querySelectorAll('.linha-produto')) {
    const insumo = tr.querySelector('.linha-produto__insumo').value;
    const qtd = numero(tr.querySelector('.linha-produto__qtd').value);
    if (!insumo) throw new Error('Escolha no cadastro todos os produtos antes de aprovar.');
    if (!(qtd > 0)) throw new Error('A quantidade gasta precisa ser maior que zero.');
    itens.push({
      insumoId: Number(insumo),
      quantidade: qtd,
      unidade: tr.querySelector('.linha-produto__unidade').value,
    });
  }
  return { talhaoIds: talhaoIds, itens: itens };
}

async function aprovar(no, l) {
  let correcao;
  try { correcao = lerCorrecao(no); } catch (e) {
    mensagem(e.message, 'erro');
    return;
  }
  const dosesPrevistas = {};
  no.querySelectorAll('.linha-produto').forEach((tr, i) => {
    const v = numero(tr.querySelector('.linha-produto__prevista').value);
    if (v !== null) dosesPrevistas[String(correcao.itens[i].insumoId)] = v;
  });
  const r = await api('POST', '/api/admin/lancamentos/' + l.id + '/aprovar', {
    taxa: numero(no.querySelector('.cartao__taxa').value),
    dosesPrevistas: dosesPrevistas,
    correcao: correcao,
  });
  if (r.status !== 200) {
    mensagem((r.corpo && r.corpo.erro) || 'Não deu para aprovar.', 'erro');
    return;
  }
  mensagem('Lançamento #' + l.id + ' aprovado. Virou a aplicação #' + r.corpo.aplicacaoId + '.', 'ok');
  carregarFila();
}

async function recusar(no, l) {
  const motivo = no.querySelector('.cartao__motivo').value.trim();
  if (!motivo) {
    mensagem('Escreva o motivo para recusar (o trabalhador vai ver).', 'erro');
    return;
  }
  const r = await api('POST', '/api/admin/lancamentos/' + l.id + '/recusar', { motivo: motivo });
  if (r.status !== 200) {
    mensagem((r.corpo && r.corpo.erro) || 'Não deu para recusar.', 'erro');
    return;
  }
  mensagem('Lançamento #' + l.id + ' recusado.', 'ok');
  carregarFila();
}

// ---------------- Início ----------------

async function iniciarLogado(usuario) {
  $('nome-usuario').textContent = usuario.nome;
  $('nome-usuario').hidden = false;
  const r = await api('GET', '/api/cadastro');
  cadastro = r.corpo;
  mostrarTela('tela-fila');
  await carregarFila();
}

async function iniciar() {
  $('form-entrar').addEventListener('submit', entrar);
  $('filtro').addEventListener('change', carregarFila);
  $('atualizar').addEventListener('click', carregarFila);
  $('sair').addEventListener('click', sair);
  const r = await api('GET', '/api/eu');
  if (r.status === 200 && r.corpo.papel === 'administrador') {
    await iniciarLogado(r.corpo);
  } else {
    mostrarEntrar();
  }
}

iniciar();
''';
