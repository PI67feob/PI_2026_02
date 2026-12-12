/// Comportamento da tela do celular: login, formulário, fila guardada no
/// celular e envio quando houver sinal.
///
/// Todo texto que veio de fora entra na página por `textContent`, nunca por
/// `innerHTML`, para ninguém conseguir injetar código pela observação.
const scriptCelular = r'''
'use strict';

const CHAVE_FILA = 'campo.fila';
const CHAVE_CADASTRO = 'campo.cadastro';
const CHAVE_USUARIO = 'campo.usuario';

const $ = (id) => document.getElementById(id);
let cadastro = lerLocal(CHAVE_CADASTRO, null);
let pessoaEscolhida = null;
let enviando = false;
let talhoesMarcados = new Set();

function lerLocal(chave, padrao) {
  try {
    const t = localStorage.getItem(chave);
    return t ? JSON.parse(t) : padrao;
  } catch (e) {
    return padrao;
  }
}

function gravarLocal(chave, valor) {
  localStorage.setItem(chave, JSON.stringify(valor));
}

function fila() { return lerLocal(CHAVE_FILA, []); }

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
  $('menu').hidden = id === 'tela-entrar';
  for (const b of document.querySelectorAll('[data-tela]')) {
    b.classList.toggle('botao--ativo', b.dataset.tela === id);
  }
  if (id === 'tela-meus') desenharMeus();
}

function atualizarAvisos() {
  const n = fila().length;
  $('qtd-fila').textContent = String(n);
  $('aviso-fila').hidden = n === 0;
  $('aviso-offline').hidden = navigator.onLine;
}

// ---------------- Entrar ----------------

async function mostrarEntrar() {
  mostrarTela('tela-entrar');
  $('form-pin').hidden = true;
  const lista = $('lista-pessoas');
  lista.replaceChildren();
  lista.hidden = false;
  let r;
  try { r = await api('GET', '/api/pessoas'); } catch (e) {
    mensagem('Sem sinal para entrar. Tente de novo perto da sede.', 'erro');
    return;
  }
  for (const p of r.corpo || []) {
    if (p.papel !== 'trabalhador') continue;
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'botao botao--grande';
    b.textContent = p.nome;
    b.addEventListener('click', () => escolherPessoa(p));
    lista.appendChild(b);
  }
  if (!lista.children.length) {
    mensagem('Nenhum trabalhador cadastrado. Peça ao administrador.', 'erro');
  }
}

function escolherPessoa(p) {
  pessoaEscolhida = p;
  $('pessoa-escolhida').textContent = p.nome;
  $('lista-pessoas').hidden = true;
  $('form-pin').hidden = false;
  $('pin').value = '';
  $('pin').focus();
}

async function entrar(evento) {
  evento.preventDefault();
  try {
    const r = await api('POST', '/api/entrar', {
      usuarioId: pessoaEscolhida.id,
      segredo: $('pin').value,
    });
    if (r.status !== 200) {
      mensagem((r.corpo && r.corpo.erro) || 'Não deu para entrar.', 'erro');
      return;
    }
    gravarLocal(CHAVE_USUARIO, r.corpo);
    mensagem('');
    await iniciarLogado(r.corpo);
  } catch (e) {
    mensagem('Sem sinal para entrar. Tente de novo perto da sede.', 'erro');
  }
}

async function sair() {
  if (fila().length && !confirmarSaida()) return;
  try { await api('POST', '/api/sair', {}); } catch (e) { /* sem sinal */ }
  localStorage.removeItem(CHAVE_USUARIO);
  $('nome-usuario').hidden = true;
  mostrarEntrar();
}

function confirmarSaida() {
  mensagem('Ainda há lançamentos guardados no celular. Envie antes de sair.', 'erro');
  return false;
}

// ---------------- Cadastro e formulário ----------------

async function carregarCadastro() {
  try {
    const r = await api('GET', '/api/cadastro');
    if (r.status === 200) {
      cadastro = r.corpo;
      gravarLocal(CHAVE_CADASTRO, cadastro);
    }
  } catch (e) { /* sem sinal: usa o guardado */ }
}

function opcoes(select, itens, vazio) {
  select.replaceChildren();
  if (vazio) {
    const o = document.createElement('option');
    o.value = '';
    o.textContent = vazio;
    select.appendChild(o);
  }
  for (const i of itens) {
    const o = document.createElement('option');
    o.value = String(i.id);
    o.textContent = i.nome;
    select.appendChild(o);
  }
}

function hoje() {
  const d = new Date();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const dia = String(d.getDate()).padStart(2, '0');
  return d.getFullYear() + '-' + m + '-' + dia;
}

function formatarNumero(n, casas) {
  return Number(n).toLocaleString('pt-BR', { maximumFractionDigits: casas ?? 2 });
}

function areasDisponiveis() {
  if (!cadastro) return [];
  if (Array.isArray(cadastro.areas) && cadastro.areas.length) {
    return cadastro.areas.map((a) => ({ chave: String(a.id), id: a.id, nome: a.nome }));
  }
  const vistas = new Set();
  const lista = [];
  for (const t of cadastro.talhoes || []) {
    const chave = t.areaId != null ? String(t.areaId) : String(t.area || '');
    if (!chave || vistas.has(chave)) continue;
    vistas.add(chave);
    lista.push({ chave: chave, id: t.areaId ?? null, nome: t.area || 'Área' });
  }
  return lista;
}

function talhoesDaAreaSelecionada() {
  const selecionada = $('area').value;
  if (!cadastro || !selecionada) return [];
  if (selecionada === '__todas__') return cadastro.talhoes || [];
  return (cadastro.talhoes || []).filter((t) => {
    const chave = t.areaId != null ? String(t.areaId) : String(t.area || '');
    return chave === selecionada;
  });
}

function atualizarBotaoMarcarArea(visiveis) {
  const botao = $('marcar-area');
  if (!visiveis.length || visiveis.length < 2) {
    botao.hidden = true;
    return;
  }
  const todosMarcados = visiveis.every((t) => talhoesMarcados.has(t.id));
  botao.textContent = todosMarcados ? 'Desmarcar área' : 'Marcar toda a área';
  botao.hidden = false;
}

function alternarMarcarArea() {
  const visiveis = talhoesDaAreaSelecionada();
  if (!visiveis.length) return;
  const todosMarcados = visiveis.every((t) => talhoesMarcados.has(t.id));
  for (const t of visiveis) {
    if (todosMarcados) talhoesMarcados.delete(t.id);
    else talhoesMarcados.add(t.id);
  }
  desenharTalhoesDaArea();
}

function atualizarResumoTalhoes() {
  const resumo = $('resumo-talhoes');
  const selecionados = (cadastro && cadastro.talhoes ? cadastro.talhoes : [])
    .filter((t) => talhoesMarcados.has(t.id));
  if (!selecionados.length) {
    resumo.hidden = true;
    resumo.textContent = '';
    return;
  }
  const totalHa = selecionados.reduce((soma, t) => soma + Number(t.hectares || 0), 0);
  const nomes = selecionados.map((t) => (t.area ? t.area + '/' : '') + t.nome).join(', ');
  resumo.textContent = selecionados.length + ' talhão(ões) marcado(s): ' +
    nomes + ' · Total: ' + formatarNumero(totalHa, 2) + ' ha';
  resumo.hidden = false;
}

function avisoVazio(pai, texto) {
  const p = document.createElement('p');
  p.className = 'aviso-vazio';
  p.textContent = texto;
  pai.appendChild(p);
}

function desenharTalhoesDaArea() {
  const talhoes = $('lista-talhoes');
  talhoes.replaceChildren();
  const selecionada = $('area').value;
  if (!selecionada) {
    avisoVazio(talhoes, 'Escolha a área acima para ver os talhões.');
    atualizarBotaoMarcarArea([]);
    atualizarResumoTalhoes();
    return;
  }
  const visiveis = talhoesDaAreaSelecionada();
  if (!visiveis.length) {
    avisoVazio(talhoes, 'Nenhum talhão cadastrado nesta área. Peça ao administrador.');
    atualizarBotaoMarcarArea([]);
    atualizarResumoTalhoes();
    return;
  }
  const mostrandoTodas = selecionada === '__todas__';
  for (const t of visiveis) {
    const l = document.createElement('label');
    l.className = 'marcar';
    const c = document.createElement('input');
    c.type = 'checkbox';
    c.value = String(t.id);
    c.name = 'talhao';
    c.checked = talhoesMarcados.has(t.id);
    c.addEventListener('change', () => {
      if (c.checked) talhoesMarcados.add(t.id);
      else talhoesMarcados.delete(t.id);
      atualizarBotaoMarcarArea(visiveis);
      atualizarResumoTalhoes();
    });
    const s = document.createElement('span');
    s.textContent = (mostrandoTodas && t.area ? t.area + ' · ' : '') +
      t.nome + ' (' + formatarNumero(t.hectares, 2) + ' ha)';
    l.append(c, s);
    talhoes.appendChild(l);
  }
  atualizarBotaoMarcarArea(visiveis);
  atualizarResumoTalhoes();
}

function montarAreas() {
  const select = $('area');
  select.replaceChildren();
  const areas = areasDisponiveis();
  if (!areas.length) {
    const o = document.createElement('option');
    o.value = '';
    o.textContent = 'Nenhuma área cadastrada';
    select.appendChild(o);
    desenharTalhoesDaArea();
    return;
  }
  if (areas.length > 1) {
    const vazio = document.createElement('option');
    vazio.value = '';
    vazio.textContent = 'Escolha a área';
    select.appendChild(vazio);
  }
  for (const a of areas) {
    const o = document.createElement('option');
    o.value = a.chave;
    o.textContent = a.nome;
    select.appendChild(o);
  }
  if (areas.length > 1) {
    const todas = document.createElement('option');
    todas.value = '__todas__';
    todas.textContent = 'Todas as áreas';
    select.appendChild(todas);
    select.value = '';
  } else {
    select.value = areas[0].chave;
  }
  desenharTalhoesDaArea();
}

function montarAplicadores() {
  const lista = $('lista-aplicadores');
  lista.replaceChildren();
  const aplicadores = (cadastro && cadastro.aplicadores) || [];
  if (!aplicadores.length) {
    avisoVazio(lista, 'Nenhum equipamento cadastrado. Peça ao administrador.');
    return;
  }
  const marcarUnico = aplicadores.length === 1;
  for (const a of aplicadores) {
    const l = document.createElement('label');
    l.className = 'marcar';
    const c = document.createElement('input');
    c.type = 'checkbox';
    c.value = String(a.id);
    c.name = 'aplicador';
    c.checked = marcarUnico;
    const s = document.createElement('span');
    const extras = [];
    if (a.capacidadeLitros != null) extras.push(formatarNumero(a.capacidadeLitros, 1) + ' L');
    if (a.capacidadeKg != null) extras.push(formatarNumero(a.capacidadeKg, 1) + ' kg');
    s.textContent = a.nome + (extras.length ? ' (máx. ' + extras.join(' / ') + ')' : '');
    l.append(c, s);
    lista.appendChild(l);
  }
}

function montarFormulario() {
  if (!cadastro) {
    mensagem('Abra esta tela uma vez com sinal para baixar as listas.', 'erro');
    return;
  }
  talhoesMarcados.clear();
  $('data').value = hoje();
  $('data').max = hoje();
  $('campo-horas').hidden = $('choveu').value !== 'sim';
  montarAreas();
  opcoes($('operacao'), cadastro.operacoes, cadastro.operacoes.length > 1 ? 'Escolha' : null);
  montarAplicadores();
  $('lista-produtos').replaceChildren();
  adicionarProduto();
}

function adicionarProduto() {
  const no = $('modelo-produto').content.firstElementChild.cloneNode(true);
  const insumo = no.querySelector('.produto__insumo');
  opcoes(insumo, cadastro.insumos, 'Escolha o produto');
  const outro = document.createElement('option');
  outro.value = 'outro';
  outro.textContent = 'Outro (não está na lista)';
  insumo.appendChild(outro);
  insumo.addEventListener('change', () => {
    no.querySelector('.produto__outro').hidden = insumo.value !== 'outro';
  });
  const unidade = no.querySelector('.produto__unidade');
  for (const u of cadastro.unidades) {
    const o = document.createElement('option');
    o.value = u;
    o.textContent = u;
    unidade.appendChild(o);
  }
  no.querySelector('.produto__remover').addEventListener('click', () => {
    if ($('lista-produtos').children.length > 1) no.remove();
  });
  $('lista-produtos').appendChild(no);
}

function codigoNovo() {
  if (window.crypto && crypto.randomUUID) return crypto.randomUUID();
  const b = new Uint8Array(16);
  crypto.getRandomValues(b);
  return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
}

function numero(texto) {
  const t = String(texto || '').trim().replace(',', '.');
  return t === '' ? null : Number(t);
}

function lerFormulario() {
  const marcadosDom = Array.from(
    document.querySelectorAll('input[name=talhao]:checked'),
    (c) => Number(c.value),
  );
  const talhaoIds = talhoesMarcados.size
    ? Array.from(talhoesMarcados)
    : marcadosDom;
  if (!talhaoIds.length) throw new Error('Escolha a área e marque pelo menos um talhão.');
  if (!$('operacao').value) throw new Error('Escolha o trabalho.');
  const aplicadorIds = Array.from(
    document.querySelectorAll('input[name=aplicador]:checked'),
    (c) => Number(c.value),
  );
  if (!aplicadorIds.length) throw new Error('Marque pelo menos um equipamento.');
  const itens = [];
  for (const p of document.querySelectorAll('#lista-produtos .produto')) {
    const escolha = p.querySelector('.produto__insumo').value;
    const qtd = numero(p.querySelector('.produto__qtd').value);
    if (!escolha) throw new Error('Escolha o produto.');
    if (!(qtd > 0)) throw new Error('Diga quanto gastou de cada produto.');
    const item = { quantidade: qtd, unidade: p.querySelector('.produto__unidade').value };
    if (escolha === 'outro') {
      const nome = p.querySelector('.produto__nome-outro').value.trim();
      if (!nome) throw new Error('Escreva o nome do produto.');
      item.produtoOutro = nome;
    } else {
      item.insumoId = Number(escolha);
    }
    itens.push(item);
  }
  const choveu = $('choveu').value === 'sim';
  return {
    codigo: codigoNovo(),
    data: $('data').value,
    operacaoId: Number($('operacao').value),
    aplicadorId: aplicadorIds[0],
    aplicadorIds: aplicadorIds,
    talhaoIds: talhaoIds,
    itens: itens,
    tanques: numero($('tanques').value),
    horasAteChuva: choveu ? (numero($('horas-chuva').value) ?? 0) : null,
    observacao: $('observacao').value.trim() || null,
    guardadoEm: new Date().toISOString(),
  };
}

function guardar(evento) {
  evento.preventDefault();
  let dados;
  try { dados = lerFormulario(); } catch (e) {
    mensagem(e.message, 'erro');
    return;
  }
  const f = fila();
  f.push(dados);
  gravarLocal(CHAVE_FILA, f);
  $('form-aplicacao').reset();
  montarFormulario();
  mensagem('Anotado! Enviando...', 'ok');
  atualizarAvisos();
  enviarFila();
}

// ---------------- Envio ----------------

async function enviarFila() {
  if (enviando) return;
  enviando = true;
  let enviados = 0;
  try {
    for (const item of fila()) {
      if (item.erro) continue;
      let r;
      try {
        const { guardadoEm, erro, ...dados } = item;
        r = await api('POST', '/api/lancamentos', dados);
      } catch (e) {
        break; // sem sinal: tenta de novo depois
      }
      if (r.status === 200) {
        gravarLocal(CHAVE_FILA, fila().filter((x) => x.codigo !== item.codigo));
        enviados++;
      } else if (r.status === 401) {
        mensagem('Entre de novo para enviar o que está guardado.', 'erro');
        mostrarEntrar();
        break;
      } else if (r.status === 400) {
        const f = fila();
        const achado = f.find((x) => x.codigo === item.codigo);
        if (achado) achado.erro = (r.corpo && r.corpo.erro) || 'Recusado pelo servidor';
        gravarLocal(CHAVE_FILA, f);
      } else {
        break;
      }
    }
  } finally {
    enviando = false;
    atualizarAvisos();
  }
  if (enviados) mensagem(enviados + ' lançamento(s) enviado(s) para aprovação.', 'ok');
}

// ---------------- Meus lançamentos ----------------

function nomeDe(lista, id) {
  const achado = (lista || []).find((x) => x.id === id);
  return achado ? achado.nome : '#' + id;
}

function nomeTalhaoComArea(lista, id) {
  const achado = (lista || []).find((x) => x.id === id);
  if (!achado) return '#' + id;
  return achado.area ? achado.area + '/' + achado.nome : achado.nome;
}

function descrever(l) {
  const c = cadastro || {};
  const talhoes = l.talhaoIds.map((id) => nomeTalhaoComArea(c.talhoes, id)).join(', ');
  const idsEquip = (l.aplicadorIds && l.aplicadorIds.length)
    ? l.aplicadorIds
    : (l.aplicadorId ? [l.aplicadorId] : []);
  const equips = idsEquip.map((id) => nomeDe(c.aplicadores, id)).join(' + ');
  const produtos = l.itens.map((i) =>
    (i.insumoId ? nomeDe(c.insumos, i.insumoId) : i.produtoOutro) +
    ' ' + String(i.quantidade).replace('.', ',') + ' ' + i.unidade).join('; ');
  return l.data.split('-').reverse().join('/') + ' - ' + talhoes +
    (equips ? ' - ' + equips : '') + ' - ' + produtos;
}

const TEXTO_SITUACAO = {
  guardado: 'Guardado no celular, falta enviar',
  erro: 'Não foi aceito',
  pendente: 'Esperando aprovação',
  aprovado: 'Aprovado',
  recusado: 'Recusado',
};

function itemLista(l, situacao, detalhe, aoDescartar) {
  const li = document.createElement('li');
  li.className = 'lancamento lancamento--' + situacao;
  const s = document.createElement('strong');
  s.className = 'lancamento__situacao';
  s.textContent = TEXTO_SITUACAO[situacao];
  const p = document.createElement('p');
  p.className = 'lancamento__texto';
  p.textContent = descrever(l);
  li.append(s, p);
  if (detalhe) {
    const d = document.createElement('p');
    d.className = 'lancamento__detalhe';
    d.textContent = detalhe;
    li.appendChild(d);
  }
  if (aoDescartar) {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'botao botao--perigo';
    b.textContent = 'Descartar';
    b.addEventListener('click', aoDescartar);
    li.appendChild(b);
  }
  return li;
}

async function desenharMeus() {
  const lista = $('lista-meus');
  lista.replaceChildren();
  for (const item of fila()) {
    lista.appendChild(item.erro
      ? itemLista(item, 'erro', item.erro, () => {
          gravarLocal(CHAVE_FILA, fila().filter((x) => x.codigo !== item.codigo));
          atualizarAvisos();
          desenharMeus();
        })
      : itemLista(item, 'guardado'));
  }
  try {
    const r = await api('GET', '/api/lancamentos/meus');
    if (r.status !== 200) return;
    for (const l of r.corpo) {
      lista.appendChild(itemLista(l, l.situacao,
        l.situacao === 'recusado' ? 'Motivo: ' + (l.motivoRecusa || '') : null));
    }
  } catch (e) { /* sem sinal: mostra só o guardado */ }
  if (!lista.children.length) {
    const li = document.createElement('li');
    li.className = 'lancamento';
    li.textContent = 'Nada anotado ainda.';
    lista.appendChild(li);
  }
}

// ---------------- Início ----------------

async function iniciarLogado(usuario) {
  $('nome-usuario').textContent = usuario.nome;
  $('nome-usuario').hidden = false;
  await carregarCadastro();
  montarFormulario();
  mostrarTela('tela-nova');
  enviarFila();
}

async function iniciar() {
  $('form-pin').addEventListener('submit', entrar);
  $('trocar-pessoa').addEventListener('click', mostrarEntrar);
  $('area').addEventListener('change', desenharTalhoesDaArea);
  $('marcar-area').addEventListener('click', alternarMarcarArea);
  $('form-aplicacao').addEventListener('submit', guardar);
  $('mais-produto').addEventListener('click', adicionarProduto);
  $('choveu').addEventListener('change', () => {
    $('campo-horas').hidden = $('choveu').value !== 'sim';
  });
  $('enviar-agora').addEventListener('click', enviarFila);
  $('sair').addEventListener('click', sair);
  for (const b of document.querySelectorAll('[data-tela]')) {
    b.addEventListener('click', () => mostrarTela(b.dataset.tela));
  }
  window.addEventListener('online', () => { atualizarAvisos(); enviarFila(); });
  window.addEventListener('offline', atualizarAvisos);
  setInterval(enviarFila, 30000);
  atualizarAvisos();

  try {
    const r = await api('GET', '/api/eu');
    if (r.status === 200) {
      gravarLocal(CHAVE_USUARIO, r.corpo);
      await iniciarLogado(r.corpo);
    } else {
      mostrarEntrar();
    }
  } catch (e) {
    // Sem sinal: se já entrou antes neste celular, deixa anotar.
    const salvo = lerLocal(CHAVE_USUARIO, null);
    if (salvo && cadastro) {
      await iniciarLogado(salvo);
    } else {
      mostrarEntrar();
    }
  }
}

iniciar();
''';
