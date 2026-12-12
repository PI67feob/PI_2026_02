/// Tela do trabalhador no celular (`/`).
///
/// Só a estrutura: o visual está em `estilo_campo.dart` e o comportamento em
/// `script_celular.dart`. Os `id` são usados pelo script; as `class` só pelo
/// estilo, então dá para trocar classes e estilo sem quebrar nada.
const paginaCelular = r'''<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Anotar aplicação</title>
<link rel="stylesheet" href="campo.css">
<script src="celular.js" defer></script>
</head>
<body class="campo">

<header class="topo">
  <h1 class="topo__titulo">Anotar aplicação</h1>
  <p class="topo__usuario" id="nome-usuario" hidden></p>
  <p class="aviso aviso--fila" id="aviso-fila" hidden>
    <span id="qtd-fila">0</span> guardado(s) no celular, falta enviar
    <button type="button" class="botao botao--secundario" id="enviar-agora">Enviar agora</button>
  </p>
  <p class="aviso aviso--offline" id="aviso-offline" hidden>Sem sinal. O que você anotar fica guardado no celular.</p>
</header>

<main class="conteudo">
<p class="mensagem" id="mensagem" role="status" hidden></p>

<!-- 1. Entrar -->
<section class="tela" id="tela-entrar" hidden>
  <h2 class="tela__titulo">Quem é você?</h2>
  <div class="lista-botoes" id="lista-pessoas"></div>
  <form class="formulario" id="form-pin" hidden>
    <p class="formulario__ajuda">Olá, <strong id="pessoa-escolhida"></strong>. Digite seu PIN.</p>
    <label class="campo-form">
      <span class="campo-form__rotulo">PIN</span>
      <input class="campo-form__entrada" id="pin" type="password" inputmode="numeric" autocomplete="current-password" maxlength="6" required>
    </label>
    <button type="submit" class="botao botao--principal">Entrar</button>
    <button type="button" class="botao botao--secundario" id="trocar-pessoa">Não sou eu</button>
  </form>
</section>

<!-- 2. Nova aplicação -->
<section class="tela" id="tela-nova" hidden>
  <h2 class="tela__titulo">Nova aplicação</h2>
  <form class="formulario" id="form-aplicacao">
    <label class="campo-form">
      <span class="campo-form__rotulo">Dia</span>
      <input class="campo-form__entrada" id="data" type="date" required>
    </label>

    <fieldset class="grupo">
      <legend class="grupo__titulo">Talhão</legend>
      <div class="lista-marcar" id="lista-talhoes"></div>
    </fieldset>

    <label class="campo-form">
      <span class="campo-form__rotulo">Trabalho</span>
      <select class="campo-form__entrada" id="operacao" required></select>
    </label>

    <label class="campo-form">
      <span class="campo-form__rotulo">Equipamento</span>
      <select class="campo-form__entrada" id="aplicador" required></select>
    </label>

    <fieldset class="grupo">
      <legend class="grupo__titulo">Produto e quanto gastou</legend>
      <div id="lista-produtos"></div>
      <button type="button" class="botao botao--secundario" id="mais-produto">+ outro produto</button>
    </fieldset>

    <label class="campo-form">
      <span class="campo-form__rotulo">Quantas bombas ou tanques (se souber)</span>
      <input class="campo-form__entrada" id="tanques" type="text" inputmode="decimal">
    </label>

    <label class="campo-form">
      <span class="campo-form__rotulo">Choveu depois?</span>
      <select class="campo-form__entrada" id="choveu">
        <option value="nao">Não</option>
        <option value="sim">Sim</option>
      </select>
    </label>
    <label class="campo-form" id="campo-horas" hidden>
      <span class="campo-form__rotulo">Quantas horas depois?</span>
      <input class="campo-form__entrada" id="horas-chuva" type="text" inputmode="decimal">
    </label>

    <label class="campo-form">
      <span class="campo-form__rotulo">Observação</span>
      <textarea class="campo-form__entrada" id="observacao" maxlength="255" rows="2"></textarea>
    </label>

    <button type="submit" class="botao botao--principal">Enviar</button>
  </form>
</section>

<!-- 3. Meus lançamentos -->
<section class="tela" id="tela-meus" hidden>
  <h2 class="tela__titulo">Meus lançamentos</h2>
  <ul class="lista-lancamentos" id="lista-meus"></ul>
</section>

<template id="modelo-produto">
  <div class="produto">
    <label class="campo-form">
      <span class="campo-form__rotulo">Produto</span>
      <select class="campo-form__entrada produto__insumo" required></select>
    </label>
    <label class="campo-form produto__outro" hidden>
      <span class="campo-form__rotulo">Nome do produto</span>
      <input class="campo-form__entrada produto__nome-outro" type="text" maxlength="80">
    </label>
    <div class="produto__quantidade">
      <label class="campo-form">
        <span class="campo-form__rotulo">Quanto gastou</span>
        <input class="campo-form__entrada produto__qtd" type="text" inputmode="decimal" required>
      </label>
      <label class="campo-form">
        <span class="campo-form__rotulo">Medida</span>
        <select class="campo-form__entrada produto__unidade"></select>
      </label>
    </div>
    <button type="button" class="botao botao--perigo produto__remover">Tirar produto</button>
  </div>
</template>
</main>

<nav class="menu-baixo" id="menu" hidden>
  <button type="button" class="botao botao--menu" data-tela="tela-nova">Nova</button>
  <button type="button" class="botao botao--menu" data-tela="tela-meus">Meus</button>
  <button type="button" class="botao botao--menu" id="sair">Sair</button>
</nav>
</body>
</html>
''';
