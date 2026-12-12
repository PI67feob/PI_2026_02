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
<title>Anotar aplicação — Caderno de Campo</title>
<link rel="stylesheet" href="campo.css">
<script src="celular.js" defer></script>
</head>
<body class="campo">

<header class="topo">
  <div class="topo__barra">
    <div class="topo__marca">
      <span class="topo__sistema">Caderno de Campo</span>
      <h1 class="topo__titulo">Anotar aplicação</h1>
    </div>
    <p class="topo__usuario" id="nome-usuario" hidden></p>
  </div>
  <div class="aviso aviso--fila" id="aviso-fila" hidden>
    <span class="aviso__texto"><strong id="qtd-fila">0</strong> guardado(s) no celular, falta enviar</span>
    <button type="button" class="botao botao--secundario aviso__acao" id="enviar-agora">Enviar agora</button>
  </div>
  <div class="aviso aviso--offline" id="aviso-offline" hidden>
    <span class="aviso__texto">Sem sinal. O que você anotar fica guardado no celular.</span>
  </div>
</header>

<main class="conteudo">
<p class="mensagem" id="mensagem" role="status" hidden></p>

<!-- 1. Entrar -->
<section class="tela" id="tela-entrar" hidden>
  <div class="tela__cabecalho">
    <h2 class="tela__titulo">Quem é você?</h2>
    <p class="tela__subtitulo">Toque no seu nome para entrar com o PIN.</p>
  </div>
  <div class="lista-botoes" id="lista-pessoas"></div>
  <form class="formulario painel-bloco" id="form-pin" hidden>
    <p class="formulario__ajuda">Olá, <strong id="pessoa-escolhida"></strong>. Digite seu PIN.</p>
    <label class="campo-form">
      <span class="campo-form__rotulo">PIN (4 a 6 números)</span>
      <input class="campo-form__entrada campo-form__entrada--mono" id="pin" type="password" inputmode="numeric" autocomplete="current-password" maxlength="6" required>
    </label>
    <button type="submit" class="botao botao--principal">Entrar</button>
    <button type="button" class="botao botao--secundario" id="trocar-pessoa">Não sou eu</button>
  </form>
</section>

<!-- 2. Nova aplicação -->
<section class="tela" id="tela-nova" hidden>
  <div class="tela__cabecalho">
    <h2 class="tela__titulo">Nova aplicação</h2>
    <p class="tela__subtitulo">Preencha o que foi feito na roça e toque em Enviar.</p>
  </div>
  <form class="formulario" id="form-aplicacao">
    <div class="painel-bloco">
      <label class="campo-form">
        <span class="campo-form__rotulo">Dia da aplicação</span>
        <input class="campo-form__entrada campo-form__entrada--mono" id="data" type="date" required>
      </label>
    </div>

    <fieldset class="grupo">
      <legend class="grupo__titulo">1. Área e talhão aplicado</legend>
      <label class="campo-form">
        <span class="campo-form__rotulo">Área da fazenda</span>
        <select class="campo-form__entrada" id="area"></select>
      </label>
      <div class="talhoes-cabecalho">
        <span class="campo-form__rotulo">Talhões da área (marque um ou mais)</span>
        <button type="button" class="botao botao--secundario botao--compacto" id="marcar-area" hidden>Marcar toda a área</button>
      </div>
      <div class="lista-marcar" id="lista-talhoes"></div>
      <p class="resumo-selecao" id="resumo-talhoes" hidden></p>
    </fieldset>

    <div class="grupo">
      <label class="campo-form">
        <span class="campo-form__rotulo">2. Trabalho realizado</span>
        <select class="campo-form__entrada" id="operacao" required></select>
      </label>

      <div class="campo-form">
        <span class="campo-form__rotulo">Equipamentos usados (marque um ou mais)</span>
        <div class="lista-marcar" id="lista-aplicadores"></div>
      </div>
    </div>

    <fieldset class="grupo">
      <legend class="grupo__titulo">3. Produto e quanto gastou</legend>
      <div id="lista-produtos"></div>
      <button type="button" class="botao botao--secundario" id="mais-produto">+ Outro produto</button>
    </fieldset>

    <div class="grupo">
      <label class="campo-form">
        <span class="campo-form__rotulo">Quantas bombas ou tanques (opcional)</span>
        <input class="campo-form__entrada campo-form__entrada--mono" id="tanques" type="text" inputmode="decimal" placeholder="Ex.: 2">
      </label>

      <label class="campo-form">
        <span class="campo-form__rotulo">Choveu depois de aplicar?</span>
        <select class="campo-form__entrada" id="choveu">
          <option value="nao">Não</option>
          <option value="sim">Sim</option>
        </select>
      </label>

      <label class="campo-form" id="campo-horas" hidden>
        <span class="campo-form__rotulo">Quantas horas depois choveu?</span>
        <input class="campo-form__entrada campo-form__entrada--mono" id="horas-chuva" type="text" inputmode="decimal" placeholder="Ex.: 2,5">
      </label>

      <label class="campo-form">
        <span class="campo-form__rotulo">Observação (opcional)</span>
        <textarea class="campo-form__entrada" id="observacao" maxlength="255" rows="2" placeholder="Algo importante para o administrador"></textarea>
      </label>
    </div>

    <button type="submit" class="botao botao--principal">Enviar aplicação</button>
  </form>
</section>

<!-- 3. Meus lançamentos -->
<section class="tela" id="tela-meus" hidden>
  <div class="tela__cabecalho">
    <h2 class="tela__titulo">Meus lançamentos</h2>
    <p class="tela__subtitulo">Acompanhe o que já foi enviado e o que ainda está no celular.</p>
  </div>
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
      <input class="campo-form__entrada produto__nome-outro" type="text" maxlength="80" placeholder="Digite o nome do produto">
    </label>
    <div class="produto__quantidade">
      <label class="campo-form">
        <span class="campo-form__rotulo">Quanto gastou</span>
        <input class="campo-form__entrada campo-form__entrada--mono produto__qtd" type="text" inputmode="decimal" placeholder="Ex.: 1,5" required>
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

<nav class="menu-baixo" id="menu" hidden aria-label="Navegação do trabalhador">
  <button type="button" class="botao botao--menu" data-tela="tela-nova">Nova</button>
  <button type="button" class="botao botao--menu" data-tela="tela-meus">Meus</button>
  <button type="button" class="botao botao--menu" id="sair">Sair</button>
</nav>
</body>
</html>
''';
