# Registro de aplicações pelo celular

O trabalhador anota a aplicação no celular logo depois do serviço, no lugar do
papelzinho. O lançamento fica **pendente** até o administrador aprovar. Só a
aprovação grava em `aplicacao`, `aplicacao_talhao` e `aplicacao_insumo`, que
são as tabelas lidas pelo estoque, pelo desperdício e pelo BI. Pendente e
recusado não contam em nada.

## Testar no computador (sem banco)

```bash
dart run bin/campo.dart --exemplo
```

- Celular do trabalhador: <http://127.0.0.1:8090/> (entre como
  "Trabalhador de teste", PIN `123456`).
- Aprovações: <http://127.0.0.1:8090/aprovacoes> ("Administrador de teste",
  senha `admin1234`).

Para abrir no celular, no mesmo Wi-Fi do computador:

```bash
dart run bin/campo.dart --exemplo --endereco=0.0.0.0
```

e no celular abra `http://IP-DO-COMPUTADOR:8090/` (o IP aparece com
`ip addr`). Sem HTTPS, o navegador não deixa a página abrir sem sinal na
primeira vez; isso fica resolvido quando o servidor estiver na AWS com HTTPS.

## Usar com o MySQL

1. Crie as tabelas (uma vez): `dart run tool/aplicar_sql.dart banco/lancamentos_campo.sql`.
2. No `.env`, preencha `CAMPO_CHAVE_SESSAO` (gere com `openssl rand -base64 32`).
3. Cadastre o administrador e os trabalhadores:
   `dart run bin/campo.dart --mysql --novo-usuario` (repita para cada pessoa).
4. Suba o servidor: `dart run bin/campo.dart --mysql`.

Para desativar alguém (celular perdido, saiu da fazenda) ou trocar PIN:
`dart run bin/campo.dart --mysql --usuarios`. Desativar derruba a sessão na hora.

## Como funciona

| Parte | Arquivo |
| --- | --- |
| Tabelas | `banco/lancamentos_campo.sql` |
| Lançamento e situação (pendente, aprovado, recusado) | `lib/campo/lancamento_campo.dart` |
| Usuário e papel (trabalhador com PIN, administrador com senha) | `lib/campo/usuario_campo.dart` |
| Login, bloqueio após 5 erros, sessão assinada | `lib/campo/autenticacao.dart`, `lib/campo/segredo.dart` |
| Aprovar, corrigir e recusar | `lib/campo/aprovacao_service.dart` |
| Memória e MySQL | `lib/campo/campo_repository.dart`, `lib/campo/campo_repository_mysql.dart` |
| Servidor e API JSON | `lib/campo/servidor_campo.dart`, `bin/campo.dart` |
| Telas (HTML, CSS e JavaScript) | `lib/campo/web/` |

- O trabalhador escolhe primeiro a **Área** da fazenda e marca um ou mais
  **Talhões** contidos nela (mantendo a seleção se combinar talhões de áreas
  diferentes). Na aprovação, o administrador confere os talhões agrupados por
  área.
- Uma operação pode usar **mais de um equipamento (aplicador)** ao mesmo
  tempo (por exemplo, drone + bomba costal para bordadura). O módulo do celular
  grava todos em `lancamento_campo_aplicador` (`aplicadorIds`). Como a tabela
  principal `aplicacao` do banco ainda possui apenas uma coluna
  `id_aplicador`, a aprovação grava uma **única** aplicação (evitando baixar o
  estoque mais de uma vez), usa o primeiro equipamento como principal e anota
  todos os equipamentos utilizados na `observacao`.
- Na tela `/aprovacoes`, a aba **Cadastros do trabalhador** permite que o
  administrador cadastre Áreas, Talhões (vinculados a uma área), Equipamentos,
  Trabalhos, Produtos e Trabalhadores (com PIN) diretamente pela web.
- O trabalhador informa a **quantidade total gasta** de cada produto (L, mL,
  kg ou g). Na aprovação, o sistema divide pela área dos talhões e chega na
  dose por hectare que o Caderno usa.
- O administrador informa a calda por hectare. Se o trabalhador disse quantos
  tanques usou e todos os equipamentos selecionados têm a mesma capacidade em
  litros cadastrada, a tela já sugere.
- A dose pedida pelo agrônomo é opcional; sem ela, fica igual à aplicada.
- O administrador pode corrigir talhões, equipamentos, produtos e quantidades
  antes de aprovar. A correção vale para a aplicação criada; o que o
  trabalhador mandou fica guardado como veio.
- Produto que não estava na lista chega como "Outro"; é preciso cadastrar (pela
  própria aba de cadastros em `/aprovacoes`) e escolher o produto antes de
  aprovar.
- Aprovar ou recusar primeiro "reserva" o lançamento com
  `UPDATE ... WHERE situacao = 'pendente'`: duplo clique ou duas abas não criam
  duas aplicações. Se o registro da aplicação falhar, ele volta a pendente.

## Sem sinal

Tudo que o trabalhador anota vai primeiro para uma fila guardada no celular e
sai sozinho quando a conexão volta (ou no botão "Enviar agora"). Cada
lançamento leva um código gerado no celular, e o servidor não grava duas vezes
o mesmo código. As listas de talhão, produto e equipamento ficam guardadas no
celular depois da primeira abertura com sinal.

## Segurança

- PIN e senha só como hash PBKDF2-SHA256 com sal; nunca em texto.
- PIN de 6 números. 5 erros seguidos bloqueiam o usuário; cada bloqueio
  seguido dura o dobro (15 min, 30 min, 1 h, 2 h). No 3º bloqueio, a tela de
  aprovações avisa o administrador; no 5º, o usuário fica travado até o
  administrador trocar o PIN (`--usuarios`). 20 erros do mesmo endereço
  bloqueiam o endereço.
- Trocar o PIN ou desativar o usuário derruba todas as sessões dele.
- Datas impossíveis (30/02) ou antes de 2000 são recusadas, e números e
  textos têm o mesmo limite das colunas do banco.
- Cookie `HttpOnly` e `SameSite=Strict` (e `Secure` com `--https`); a API só
  aceita JSON e recusa pedido de outro site.
- Cabeçalhos de proteção (CSP, `X-Frame-Options`, `nosniff`); texto do usuário
  sempre entra na página como texto, nunca como HTML.
- Este servidor é separado do painel da fazenda: só ele vai para a internet.

## Próximas etapas

6. Página que abre sem sinal mesmo na primeira vez (service worker, precisa de
   HTTPS).
7. Foto opcional.
8. Servidor na AWS (EC2 + Caddy + DuckDNS), com o RDS aceitando só essa EC2.
   A EC2 vem com o relógio em UTC: rode o serviço com
   `Environment=TZ=America/Sao_Paulo` no systemd, senão depois das 21h de
   Brasília o "dia de hoje" e os horários de envio e aprovação saem errados.
