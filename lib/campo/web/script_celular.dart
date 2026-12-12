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

function montarFormulario() {
  if (!cadastro) {
    mensagem('Abra esta tela uma vez com sinal para baixar as listas.', 'erro');
    return;
  }
  $('data').value = hoje();
  $('data').max = hoje();
  const talhoes = $('lista-talhoes');
  talhoes.replaceChildren();
  for (const t of cadastro.talhoes) {
    const l = document.createElement('label');
    l.className = 'marcar';
    const c = document.createElement('input');
    c.type = 'checkbox';
    c.value = String(t.id);
    c.name = 'talhao';
    const s = document.createElement('span');
    s.textContent = t.nome + ' (' + t.area + ', ' + t.hectares + ' ha)';
    l.append(c, s);
    talhoes.appendChild(l);
  }
  opcoes($('operacao'), cadastro.operacoes, cadastro.operacoes.length > 1 ? 'Escolha' : null);
  opcoes($('aplicador'), cadastro.aplicadores, cadastro.aplicadores.length > 1 ? 'Escolha' : null);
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
  const talhaoIds = Array.from(
    document.querySelectorAll('input[name=talhao]:checked'),
    (c) => Number(c.value),
  );
  if (!talhaoIds.length) throw new Error('Marque pelo menos um talhão.');
  if (!$('operacao').value) throw new Error('Escolha o trabalho.');
  if (!$('aplicador').value) throw new Error('Escolha o equipamento.');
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
    aplicadorId: Number($('aplicador').value),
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

function descrever(l) {
  const c = cadastro || {};
  const talhoes = l.talhaoIds.map((id) => nomeDe(c.talhoes, id)).join(', ');
  const produtos = l.itens.map((i) =>
    (i.insumoId ? nomeDe(c.insumos, i.insumoId) : i.produtoOutro) +
    ' ' + String(i.quantidade).replace('.', ',') + ' ' + i.unidade).join('; ');
  return l.data.split('-').reverse().join('/') + ' - ' + talhoes + ' - ' + produtos;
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
