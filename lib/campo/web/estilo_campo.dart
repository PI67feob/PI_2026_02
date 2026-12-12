/// Visual das telas do celular e de aprovações (`/campo.css`).
///
/// É o único lugar com aparência: trocar o desenho (por exemplo, para o IBM
/// Carbon) é mexer só aqui e nas `class` das páginas, sem tocar nos `id` nem
/// nos scripts. Por enquanto é um estilo simples: letra grande, botões
/// grandes e bom contraste para usar no sol.
const estiloCampo = r'''
:root {
  --cor-texto: #161616;
  --cor-fundo: #f4f4f4;
  --cor-cartao: #ffffff;
  --cor-borda: #8d8d8d;
  --cor-principal: #0f62fe;
  --cor-perigo: #da1e28;
  --cor-ok: #24a148;
  --cor-aviso: #f1c21b;
}

* { box-sizing: border-box; }

body.campo {
  margin: 0;
  font-family: system-ui, sans-serif;
  font-size: 18px;
  line-height: 1.4;
  color: var(--cor-texto);
  background: var(--cor-fundo);
  padding-bottom: 5rem;
}

.topo { padding: 0.75rem 1rem; background: var(--cor-texto); color: #fff; }
.topo__titulo { margin: 0; font-size: 1.3rem; }
.topo__usuario { margin: 0.25rem 0 0; }

.conteudo { padding: 1rem; max-width: 60rem; margin: 0 auto; }

.tela__titulo { font-size: 1.2rem; margin: 0 0 1rem; }

.aviso { margin: 0.5rem 0 0; padding: 0.5rem; color: var(--cor-texto); }
.aviso--fila { background: var(--cor-aviso); }
.aviso--offline { background: #fff; }
.aviso--alerta { background: #fff1f1; border-left: 6px solid var(--cor-perigo); }

.mensagem { padding: 0.75rem; border-left: 6px solid var(--cor-principal); background: var(--cor-cartao); }
.mensagem--erro { border-color: var(--cor-perigo); }
.mensagem--ok { border-color: var(--cor-ok); }

.formulario { display: flex; flex-direction: column; gap: 1rem; }
.campo-form { display: flex; flex-direction: column; gap: 0.25rem; }
.campo-form__rotulo { font-weight: 600; }
.campo-form__entrada {
  font: inherit;
  padding: 0.75rem;
  min-height: 3rem;
  border: 2px solid var(--cor-borda);
  background: #fff;
  width: 100%;
}

.grupo { border: 2px solid var(--cor-borda); padding: 0.75rem; margin: 0; background: var(--cor-cartao); }
.grupo__titulo { font-weight: 600; padding: 0 0.25rem; }

.lista-marcar { display: flex; flex-direction: column; gap: 0.5rem; }
.marcar { display: flex; align-items: center; gap: 0.75rem; min-height: 3rem; }
.marcar input { width: 1.75rem; height: 1.75rem; }

.lista-botoes { display: flex; flex-direction: column; gap: 0.75rem; }

.botao {
  font: inherit;
  font-weight: 600;
  min-height: 3.25rem;
  padding: 0.75rem 1rem;
  border: 2px solid var(--cor-texto);
  background: #fff;
  color: var(--cor-texto);
  cursor: pointer;
}
.botao--principal { background: var(--cor-principal); border-color: var(--cor-principal); color: #fff; }
.botao--grande { min-height: 4rem; font-size: 1.2rem; text-align: left; }
.botao--perigo { border-color: var(--cor-perigo); color: var(--cor-perigo); }
.botao--ativo { background: var(--cor-texto); color: #fff; }

.produto { display: flex; flex-direction: column; gap: 0.75rem; padding-bottom: 0.75rem; margin-bottom: 0.75rem; border-bottom: 1px solid var(--cor-borda); }
.produto__quantidade { display: grid; grid-template-columns: 2fr 1fr; gap: 0.5rem; }

.menu-baixo {
  position: fixed; left: 0; right: 0; bottom: 0;
  display: grid; grid-template-columns: repeat(3, 1fr);
  background: var(--cor-cartao); border-top: 2px solid var(--cor-texto);
}
.botao--menu { border: 0; min-height: 4rem; }

.lista-lancamentos { list-style: none; padding: 0; margin: 0; display: flex; flex-direction: column; gap: 0.75rem; }
.lancamento { background: var(--cor-cartao); padding: 0.75rem; border-left: 6px solid var(--cor-borda); }
.lancamento--guardado { border-color: var(--cor-aviso); }
.lancamento--erro, .lancamento--recusado { border-color: var(--cor-perigo); }
.lancamento--aprovado { border-color: var(--cor-ok); }
.lancamento--pendente { border-color: var(--cor-principal); }
.lancamento__texto, .lancamento__detalhe { margin: 0.25rem 0; }

.barra { display: flex; flex-wrap: wrap; gap: 0.75rem; align-items: end; }
.resumo-fila { font-weight: 600; }
.lista-cartoes { display: flex; flex-direction: column; gap: 1rem; }
.cartao { background: var(--cor-cartao); padding: 1rem; border-left: 6px solid var(--cor-borda); }
.cartao--pendente { border-color: var(--cor-principal); }
.cartao--aprovado { border-color: var(--cor-ok); }
.cartao--recusado { border-color: var(--cor-perigo); }
.cartao__topo { display: flex; justify-content: space-between; gap: 1rem; }
.cartao__titulo { margin: 0; font-size: 1.1rem; }
.cartao__dados { display: grid; grid-template-columns: max-content 1fr; gap: 0.25rem 1rem; }
.cartao__dados dt { font-weight: 600; }
.cartao__dados dd { margin: 0; }
.etiqueta { padding: 0.1rem 0.5rem; border: 1px solid var(--cor-borda); height: fit-content; }

.tabela { width: 100%; border-collapse: collapse; }
.tabela th, .tabela td { text-align: left; padding: 0.25rem; vertical-align: middle; }

[hidden] { display: none !important; }
''';
