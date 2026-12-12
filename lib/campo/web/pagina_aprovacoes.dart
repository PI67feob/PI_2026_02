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
<title>Aprovações do campo</title>
<link rel="stylesheet" href="campo.css">
<script src="aprovacoes.js" defer></script>
</head>
<body class="campo campo--admin">

<header class="topo">
  <h1 class="topo__titulo">Aprovações do campo</h1>
  <p class="topo__usuario" id="nome-usuario" hidden></p>
</header>

<main class="conteudo">
<p class="mensagem" id="mensagem" role="status" hidden></p>

<section class="tela" id="tela-entrar" hidden>
  <h2 class="tela__titulo">Entrar como administrador</h2>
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
</section>

<section class="tela" id="tela-fila" hidden>
  <div class="barra">
    <label class="campo-form">
      <span class="campo-form__rotulo">Mostrar</span>
      <select class="campo-form__entrada" id="filtro">
        <option value="pendente">Pendentes</option>
        <option value="aprovado">Aprovados</option>
        <option value="recusado">Recusados</option>
        <option value="todos">Todos</option>
      </select>
    </label>
    <button type="button" class="botao botao--secundario" id="atualizar">Atualizar</button>
    <button type="button" class="botao botao--secundario" id="sair">Sair</button>
  </div>
  <p class="aviso aviso--alerta" id="alertas" hidden></p>
  <p class="resumo-fila" id="resumo-fila"></p>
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
        <legend class="grupo__titulo">Talhões</legend>
        <div class="lista-marcar cartao__talhoes"></div>
      </fieldset>
      <fieldset class="grupo">
        <legend class="grupo__titulo">Produtos</legend>
        <table class="tabela">
          <thead><tr><th>Produto</th><th>Gasto</th><th>Medida</th><th>Dose aplicada</th><th>Dose pedida (opcional)</th></tr></thead>
          <tbody class="cartao__produtos"></tbody>
        </table>
      </fieldset>
      <label class="campo-form">
        <span class="campo-form__rotulo">Calda por hectare (L/ha)</span>
        <input class="campo-form__entrada cartao__taxa" type="text" inputmode="decimal" required>
      </label>
      <div class="barra">
        <button type="submit" class="botao botao--principal">Aprovar</button>
      </div>
      <label class="campo-form">
        <span class="campo-form__rotulo">Motivo para recusar</span>
        <input class="campo-form__entrada cartao__motivo" type="text" maxlength="255">
      </label>
      <div class="barra">
        <button type="button" class="botao botao--perigo cartao__recusar">Recusar</button>
      </div>
    </form>
  </article>
</template>
</main>
</body>
</html>
''';
