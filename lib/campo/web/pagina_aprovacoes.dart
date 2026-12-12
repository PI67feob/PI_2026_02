/// Tela de aprovações do administrador (`/aprovacoes`).
///
/// Só a estrutura: o visual está em `estilo_campo.dart` e o comportamento em
/// `script_aprovacoes.dart`. Os `id` são usados pelo script; as `class` só
/// pelo estilo.
const paginaAprovacoes = r'''<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Aprovações do campo — Caderno de Campo</title>
<link rel="stylesheet" href="campo.css">
<script src="aprovacoes.js" defer></script>
</head>
<body class="campo campo--admin">

<header class="topo">
  <div class="topo__barra">
    <div class="topo__marca">
      <span class="topo__sistema">Caderno de Campo · Administração</span>
      <h1 class="topo__titulo">Aprovações do campo</h1>
    </div>
    <p class="topo__usuario" id="nome-usuario" hidden></p>
  </div>
</header>

<main class="conteudo">
<p class="mensagem" id="mensagem" role="status" hidden></p>

<section class="tela" id="tela-entrar" hidden>
  <div class="painel-bloco painel-bloco--estreito">
    <div class="tela__cabecalho">
      <h2 class="tela__titulo">Entrar como administrador</h2>
      <p class="tela__subtitulo">Confira, corrija e aprove os lançamentos enviados do campo.</p>
    </div>
    <form class="formulario" id="form-entrar">
      <label class="campo-form">
        <span class="campo-form__rotulo">Administrador</span>
        <select class="campo-form__entrada" id="admin" required></select>
      </label>
      <label class="campo-form">
        <span class="campo-form__rotulo">Senha</span>
        <input class="campo-form__entrada" id="senha" type="password" autocomplete="current-password" required>
      </label>
      <button type="submit" class="botao botao--principal">Entrar</button>
    </form>
  </div>
</section>

<section class="tela" id="tela-fila" hidden>
  <div class="barra barra-fila">
    <label class="campo-form barra-fila__filtro">
      <span class="campo-form__rotulo">Mostrar lançamentos</span>
      <select class="campo-form__entrada" id="filtro">
        <option value="pendente">Pendentes</option>
        <option value="aprovado">Aprovados</option>
        <option value="recusado">Recusados</option>
        <option value="todos">Todos</option>
      </select>
    </label>
    <div class="barra-fila__acoes">
      <button type="button" class="botao botao--secundario" id="atualizar">Atualizar</button>
      <button type="button" class="botao botao--secundario" id="sair">Sair</button>
    </div>
  </div>
  <div class="fila-meta">
    <p class="resumo-fila" id="resumo-fila"></p>
  </div>
  <div class="lista-cartoes" id="lista"></div>
</section>

<template id="modelo-cartao">
  <article class="cartao">
    <header class="cartao__topo">
      <h3 class="cartao__titulo"></h3>
      <span class="etiqueta cartao__situacao"></span>
    </header>
    <dl class="cartao__dados"></dl>
    <form class="formulario cartao__decisao" hidden>
      <fieldset class="grupo">
        <legend class="grupo__titulo">Talhões confirmados</legend>
        <div class="cartao__talhoes"></div>
      </fieldset>
      <fieldset class="grupo">
        <legend class="grupo__titulo">Produtos e doses calculadas</legend>
        <div class="tabela-scroll">
          <table class="tabela">
            <thead>
              <tr>
                <th>Produto</th>
                <th>Gasto</th>
                <th>Medida</th>
                <th>Dose aplicada</th>
                <th>Dose pedida (opcional)</th>
              </tr>
            </thead>
            <tbody class="cartao__produtos"></tbody>
          </table>
        </div>
      </fieldset>
      <div class="decisao-grid">
        <div class="decisao-bloco decisao-bloco--aprovar">
          <label class="campo-form">
            <span class="campo-form__rotulo">Calda por hectare (L/ha)</span>
            <input class="campo-form__entrada campo-form__entrada--mono cartao__taxa" type="text" inputmode="decimal" required>
          </label>
          <button type="submit" class="botao botao--principal">Aprovar lançamento</button>
        </div>
        <div class="decisao-bloco decisao-bloco--recusar">
          <label class="campo-form">
            <span class="campo-form__rotulo">Motivo para recusar</span>
            <input class="campo-form__entrada cartao__motivo" type="text" maxlength="255" placeholder="Explique para o trabalhador ver no celular">
          </label>
          <button type="button" class="botao botao--perigo cartao__recusar">Recusar lançamento</button>
        </div>
      </div>
    </form>
  </article>
</template>
</main>
</body>
</html>
''';
