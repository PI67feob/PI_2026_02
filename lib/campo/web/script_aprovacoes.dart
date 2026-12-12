/// Comportamento da tela de aprovações: login do administrador, fila,
/// correção, aprovar e recusar.
///
/// Todo texto que veio de fora entra na página por `textContent`, nunca por
/// `innerHTML`.
const scriptAprovacoes = r'''
'use strict';

const $ = (id) => document.getElementById(id);
let cadastro = null;
let pessoas = [];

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
  $('sair').hidden = true;
  $('menu-admin').hidden = true;
  const r = await api('GET', '/api/pessoas');
  pessoas = r.corpo || [];
  const admins = pessoas.filter((p) => p.papel === 'administrador');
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
  const lista = $('lista');
  lista.replaceChildren();
  $('resumo-fila').textContent = r.corpo.length + ' lançamento(s)';
  for (const l of r.corpo) lista.appendChild(cartao(l));
}

function dado(dl, rotulo, valor) {
  if (valor === null || valor === undefined || valor === '') return;
  const dt = document.createElement('dt');
  dt.textContent = rotulo;
  const dd = document.createElement('dd');
  dd.textContent = valor;
  dl.append(dt, dd);
}

function areaDeTalhao(id) {
  const t = (cadastro && cadastro.talhoes ? cadastro.talhoes : []).find((x) => x.id === id);
  return t ? (t.area || '') : '';
}

function nomeTalhaoComArea(id) {
  const t = (cadastro && cadastro.talhoes ? cadastro.talhoes : []).find((x) => x.id === id);
  if (!t) return '#' + id;
  return t.area ? t.area + ' / ' + t.nome : t.nome;
}

function cartao(l) {
  const no = $('modelo-cartao').content.firstElementChild.cloneNode(true);
  no.classList.add('cartao--' + l.situacao);
  no.querySelector('.cartao__titulo').textContent =
    '#' + l.id + ' - ' + l.data.split('-').reverse().join('/') + ' - ' + (l.autor || '');
  no.querySelector('.cartao__situacao').textContent = l.situacao;

  const aplicadorIds = (l.aplicadorIds && l.aplicadorIds.length)
    ? l.aplicadorIds
    : (l.aplicadorId ? [l.aplicadorId] : []);
  const areas = Array.from(new Set(l.talhaoIds.map(areaDeTalhao).filter(Boolean)));

  const dl = no.querySelector('.cartao__dados');
  dado(dl, areas.length > 1 ? 'Áreas' : 'Área', areas.join(', '));
  dado(dl, 'Talhões', l.talhaoIds.map(nomeTalhaoComArea).join(', ') +
    ' (' + formatar(l.sugestao.areaTotalHa, 2) + ' ha)');
  dado(dl, 'Trabalho', nomeDe(cadastro.operacoes, l.operacaoId));
  dado(dl, aplicadorIds.length > 1 ? 'Equipamentos' : 'Equipamento',
    aplicadorIds.map((id) => nomeDe(cadastro.aplicadores, id)).join(' + '));
  dado(dl, 'Produtos', l.itens.map((i) =>
    (i.insumoId ? nomeDe(cadastro.insumos, i.insumoId) : i.produtoOutro + ' (fora do cadastro)') +
    ': ' + formatar(i.quantidade) + ' ' + i.unidade).join('; '));
  dado(dl, 'Tanques', l.tanques === null ? null : formatar(l.tanques));
  dado(dl, 'Chuva', l.horasAteChuva === null ? 'não choveu' : formatar(l.horasAteChuva) + ' h depois');
  dado(dl, 'Observação', l.observacao);
  dado(dl, 'Enviado em', new Date(l.enviadoEm).toLocaleString('pt-BR'));
  dado(dl, 'Motivo da recusa', l.motivoRecusa);
  dado(dl, 'Aplicação criada', l.aplicacaoId ? '#' + l.aplicacaoId : null);

  if (l.situacao === 'pendente') {
    const outros = l.itens
      .filter((i) => !i.insumoId && i.produtoOutro)
      .map((i) => i.produtoOutro);
    if (outros.length) {
      const atalhos = no.querySelector('.cartao__atalhos');
      atalhos.hidden = false;
      for (const nomeOutro of Array.from(new Set(outros))) {
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'botao botao--secundario botao--compacto';
        b.textContent = 'Cadastrar produto novo: ' + nomeOutro;
        b.addEventListener('click', () => abrirCadastroProduto(nomeOutro));
        atalhos.appendChild(b);
      }
    }
    montarDecisao(no, l);
  }
  return no;
}

function montarDecisao(no, l) {
  const form = no.querySelector('.cartao__decisao');
  form.hidden = false;

  const talhoes = no.querySelector('.cartao__talhoes');
  const gruposPorArea = new Map();
  for (const t of cadastro.talhoes) {
    const areaNome = t.area || 'Sem área';
    if (!gruposPorArea.has(areaNome)) gruposPorArea.set(areaNome, []);
    gruposPorArea.get(areaNome).push(t);
  }
  for (const [areaNome, listaTalhoes] of gruposPorArea.entries()) {
    const bloco = document.createElement('div');
    bloco.className = 'grupo-area';
    const titulo = document.createElement('p');
    titulo.className = 'grupo-area__titulo';
    titulo.textContent = 'Área: ' + areaNome;
    const grade = document.createElement('div');
    grade.className = 'grupo-area__lista';
    for (const t of listaTalhoes) {
      const rotulo = document.createElement('label');
      rotulo.className = 'marcar';
      const c = document.createElement('input');
      c.type = 'checkbox';
      c.value = String(t.id);
      c.checked = l.talhaoIds.includes(t.id);
      const s = document.createElement('span');
      s.textContent = t.nome + ' (' + formatar(t.hectares, 2) + ' ha)';
      rotulo.append(c, s);
      grade.appendChild(rotulo);
    }
    bloco.append(titulo, grade);
    talhoes.appendChild(bloco);
  }

  const aplicadorIds = (l.aplicadorIds && l.aplicadorIds.length)
    ? l.aplicadorIds
    : (l.aplicadorId ? [l.aplicadorId] : []);
  const aplicadores = no.querySelector('.cartao__aplicadores');
  for (const a of cadastro.aplicadores) {
    const rotulo = document.createElement('label');
    rotulo.className = 'marcar';
    const c = document.createElement('input');
    c.type = 'checkbox';
    c.value = String(a.id);
    c.checked = aplicadorIds.includes(a.id);
    const s = document.createElement('span');
    s.textContent = a.nome;
    rotulo.append(c, s);
    aplicadores.appendChild(rotulo);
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
    const campoTaxa = no.querySelector('.cartao__taxa');
    if (!campoTaxa.value.trim() && r.corpo.taxaSugerida) {
      campoTaxa.value = formatar(r.corpo.taxaSugerida, 1);
    }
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
  const aplicadorIds = Array.from(
    no.querySelectorAll('.cartao__aplicadores input:checked'),
    (c) => Number(c.value),
  );
  if (!aplicadorIds.length) throw new Error('Marque pelo menos um equipamento.');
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
  return { talhaoIds: talhaoIds, aplicadorIds: aplicadorIds, itens: itens };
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

// ---------------- Cadastros do sistema ----------------

async function carregarCadastroBase() {
  const [rc, rp] = await Promise.all([
    api('GET', '/api/cadastro'),
    api('GET', '/api/pessoas'),
  ]);
  if (rc.status === 200) cadastro = rc.corpo;
  if (rp.status === 200) pessoas = rp.corpo || [];
}

function preencherListaCadastro(idLista, idQtd, itens, textoItem, vazio) {
  $(idQtd).textContent = String(itens.length);
  const ul = $(idLista);
  ul.replaceChildren();
  if (!itens.length) {
    const li = document.createElement('li');
    li.className = 'item-cadastro item-cadastro--vazio';
    li.textContent = vazio;
    ul.appendChild(li);
    return;
  }
  for (const item of itens) {
    const li = document.createElement('li');
    li.className = 'item-cadastro';
    li.textContent = textoItem(item);
    ul.appendChild(li);
  }
}

function desenharCadastrosAdmin() {
  if (!cadastro) return;
  const areas = cadastro.areas || [];
  const selectArea = $('cad-talhao-area');
  const selecionadaAntes = selectArea.value;
  selectArea.replaceChildren();
  if (!areas.length) {
    const o = document.createElement('option');
    o.value = '';
    o.textContent = 'Cadastre uma área primeiro';
    selectArea.appendChild(o);
  } else {
    for (const a of areas) {
      const o = document.createElement('option');
      o.value = String(a.id);
      o.textContent = a.nome;
      if (String(a.id) === selecionadaAntes) o.selected = true;
      selectArea.appendChild(o);
    }
  }

  preencherListaCadastro(
    'lista-cad-areas',
    'qtd-cad-areas',
    areas,
    (a) => a.nome,
    'Nenhuma área cadastrada.',
  );
  preencherListaCadastro(
    'lista-cad-talhoes',
    'qtd-cad-talhoes',
    cadastro.talhoes || [],
    (t) => (t.area ? t.area + ' / ' : '') + t.nome + ' — ' + formatar(t.hectares, 2) + ' ha',
    'Nenhum talhão cadastrado.',
  );
  preencherListaCadastro(
    'lista-cad-aplicadores',
    'qtd-cad-aplicadores',
    cadastro.aplicadores || [],
    (a) => {
      const caps = [];
      if (a.capacidadeLitros != null) caps.push(formatar(a.capacidadeLitros, 1) + ' L');
      if (a.capacidadeKg != null) caps.push(formatar(a.capacidadeKg, 1) + ' kg');
      return a.nome + (caps.length ? ' (máx. ' + caps.join(' / ') + ')' : '');
    },
    'Nenhum equipamento cadastrado.',
  );
  preencherListaCadastro(
    'lista-cad-operacoes',
    'qtd-cad-operacoes',
    cadastro.operacoes || [],
    (o) => o.nome,
    'Nenhum trabalho cadastrado.',
  );
  preencherListaCadastro(
    'lista-cad-insumos',
    'qtd-cad-insumos',
    cadastro.insumos || [],
    (i) => i.nome + ' · ' + i.tipo + (i.marca ? ' (' + i.marca + ')' : ''),
    'Nenhum produto cadastrado.',
  );
  const trabalhadores = (pessoas || []).filter((p) => p.papel === 'trabalhador');
  preencherListaCadastro(
    'lista-cad-trabalhadores',
    'qtd-cad-trabalhadores',
    trabalhadores,
    (p) => p.nome,
    'Nenhum trabalhador cadastrado.',
  );
}

async function enviarCadastro(endpoint, payload, form, textoOk) {
  const r = await api('POST', '/api/admin/cadastros/' + endpoint, payload);
  if (r.status === 401 || r.status === 403) {
    mostrarEntrar();
    return;
  }
  if (r.status !== 200) {
    mensagem((r.corpo && r.corpo.erro) || 'Não deu para cadastrar.', 'erro');
    return;
  }
  form.reset();
  await carregarCadastroBase();
  desenharCadastrosAdmin();
  mensagem(textoOk(r.corpo), 'ok');
}

async function abrirCadastroProduto(nome) {
  await alternarAbaAdmin('tela-cadastros');
  $('cad-insumo-nome').value = nome;
  $('cad-insumo-tipo').focus();
}

async function alternarAbaAdmin(idTela) {
  mostrarTela(idTela);
  for (const b of document.querySelectorAll('.aba-admin')) {
    b.classList.toggle('aba-admin--ativa', b.dataset.aba === idTela);
  }
  if (idTela === 'tela-fila') {
    await carregarCadastroBase();
    await carregarFila();
  } else if (idTela === 'tela-cadastros') {
    await carregarCadastroBase();
    desenharCadastrosAdmin();
  }
}

// ---------------- Início ----------------

async function iniciarLogado(usuario) {
  $('nome-usuario').textContent = usuario.nome;
  $('nome-usuario').hidden = false;
  $('sair').hidden = false;
  $('menu-admin').hidden = false;
  await carregarCadastroBase();
  desenharCadastrosAdmin();
  await alternarAbaAdmin('tela-fila');
}

async function iniciar() {
  $('form-entrar').addEventListener('submit', entrar);
  $('filtro').addEventListener('change', carregarFila);
  $('atualizar').addEventListener('click', async () => {
    await carregarCadastroBase();
    await carregarFila();
  });
  $('sair').addEventListener('click', sair);
  for (const b of document.querySelectorAll('.aba-admin')) {
    b.addEventListener('click', () => alternarAbaAdmin(b.dataset.aba));
  }

  $('form-cad-area').addEventListener('submit', (e) => {
    e.preventDefault();
    enviarCadastro(
      'area',
      { nome: $('cad-area-nome').value.trim() },
      e.target,
      (d) => 'Área "' + d.nome + '" cadastrada!',
    );
  });
  $('form-cad-talhao').addEventListener('submit', (e) => {
    e.preventDefault();
    enviarCadastro(
      'talhao',
      {
        areaId: Number($('cad-talhao-area').value),
        nome: $('cad-talhao-nome').value.trim(),
        hectares: numero($('cad-talhao-hectares').value),
      },
      e.target,
      (d) => 'Talhão "' + d.nome + '" cadastrado em ' + d.area + '!',
    );
  });
  $('form-cad-aplicador').addEventListener('submit', (e) => {
    e.preventDefault();
    enviarCadastro(
      'aplicador',
      {
        tipo: $('cad-aplicador-tipo').value,
        modelo: $('cad-aplicador-modelo').value.trim(),
        capacidadeLitros: numero($('cad-aplicador-litros').value),
        capacidadeKg: numero($('cad-aplicador-kg').value),
      },
      e.target,
      (d) => 'Equipamento "' + d.nome + '" cadastrado!',
    );
  });
  $('form-cad-operacao').addEventListener('submit', (e) => {
    e.preventDefault();
    enviarCadastro(
      'operacao',
      { nome: $('cad-operacao-nome').value.trim() },
      e.target,
      (d) => 'Trabalho "' + d.nome + '" cadastrado!',
    );
  });
  $('form-cad-insumo').addEventListener('submit', (e) => {
    e.preventDefault();
    enviarCadastro(
      'insumo',
      {
        nome: $('cad-insumo-nome').value.trim(),
        tipo: $('cad-insumo-tipo').value.trim(),
        marca: $('cad-insumo-marca').value.trim() || null,
      },
      e.target,
      (d) => 'Produto "' + d.nome + '" cadastrado!',
    );
  });
  $('form-cad-trabalhador').addEventListener('submit', (e) => {
    e.preventDefault();
    enviarCadastro(
      'trabalhador',
      {
        nome: $('cad-trab-nome').value.trim(),
        pin: $('cad-trab-pin').value.trim(),
      },
      e.target,
      (d) => 'Trabalhador "' + d.nome + '" cadastrado para acesso no celular!',
    );
  });

  const r = await api('GET', '/api/eu');
  if (r.status === 200 && r.corpo.papel === 'administrador') {
    await iniciarLogado(r.corpo);
  } else {
    mostrarEntrar();
  }
}

iniciar();
''';
