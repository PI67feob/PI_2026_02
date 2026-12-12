# Durabilidade: o sistema aguenta anos de uso?

Revisão feita em 12/12/2026 no branch `nao-mexer` (e no PR 34, registro pelo
celular). Todos os scripts de `banco/` foram rodados num MySQL 8.0.46 de
verdade, e o programa gravou e leu de volta em cada tabela nova.

## O que foi corrigido

| Problema | O que acontecia | O que mudou |
|---|---|---|
| Conexão que cai | O RDS derruba a conexão parada depois de 8 horas. O painel web e o servidor do celular ficam ligados por dias: a partir daí, todo pedido dava "Erro de persistência" até reiniciar o programa. | `ConexaoMysql` testa a conexão antes de usar e reconecta sozinha. Um comando que falhou no meio não é repetido (poderia gravar duas vezes). |
| Dois pedidos ao mesmo tempo | O painel atende vários pedidos juntos, mas a conexão é uma só. Dois salvamentos ao mesmo tempo davam "Already in transaction", ou os comandos de um entravam na transação do outro. | Os pedidos entram numa fila (um por vez). |
| Entrada no galpão sumia | "Registrar entrada no galpão" guardava só na memória, mesmo com o MySQL. Ao fechar o programa, a entrada sumia e o estoque voltava a mostrar "Falta repor". | Com o MySQL, a entrada vira uma `compra` + `item_compra` (marcada "Entrada no galpão") e conta no estoque para sempre. |
| Estoque errado sem aviso | Se a leitura das entradas falhasse, o programa fingia que não havia entrada nenhuma. | Agora aparece o erro. |
| Acentos nos scripts SQL | Rodando um script por um cliente em latin1 (o `mysql` no terminal de um Linux sem UTF-8), "Variável" e "galão" ficavam corrompidos nos ENUM, e gravar uma conta "Variável" falhava. | `SET NAMES utf8mb4;` no começo dos scripts. |
| Erro sem rastro | O erro técnico do MySQL era escondido e não ia para lugar nenhum. | Vai para `logs/erros.log`, com data e hora. O arquivo troca sozinho em 1 MB, então nunca cresce. |
| Banco atrasado | Se faltava rodar um script (ex.: `despesas.sql`), o menu só dizia "Erro de persistência". | `dart run bin/testar_conexao.dart` diz qual tabela falta e qual script rodar. |
| Sem cópia fora da AWS | Não havia. | `dart run tool/copia_de_seguranca.dart` grava todas as tabelas em CSV (abre no Excel). A folha não entra, de propósito. |
| CI não rodava no `nao-mexer` | O CI só rodava em PR para a `main`. | Roda também no `nao-mexer`. |

## Conferido e está bem

- Todos os scripts (`schema`, `triggers`, `alter_aplicacao_reaplicacao`,
  `notas_fiscais`, `despesas`, `folha`, `lancamentos_campo`) rodam limpos no
  MySQL 8, e os que dizem "pode rodar mais de uma vez" rodam mesmo.
- Dinheiro: é `double` no Dart, mas `DECIMAL` no banco, e as contas arredondam
  para centavos com tolerância de meio centavo. Para o tamanho da fazenda não
  dá diferença; trocar tudo para centavos inteiros não compensa o risco.
- Safra que atravessa o ano (julho a junho), datas `dd/mm/aa`, 31/02 recusado.
- Trazer a mesma planilha de novo não duplica: notas usam a chave da compra;
  folha e despesas trocam só os meses que vieram no arquivo.
- Arquivos CSV locais são gravados por um arquivo temporário (uma queda de luz
  no meio não estraga o arquivo).
- Volume: mesmo com 10 anos de notas, aplicações e despesas, são dezenas de
  milhares de linhas. Ler tudo na memória continua rápido.
- `pubspec.lock` está no Git, então as versões das bibliotecas não mudam
  sozinhas.

## O que fica para depois (e por quê)

1. **Modo offline do Caderno perde o que foi digitado.** Com `--mysql` e a AWS
   fora do ar, o programa abre em memória: aplicações cadastradas ali somem ao
   fechar. O aviso aparece, mas é fácil não ler. Sugestão: no modo offline,
   não deixar cadastrar aplicação (só consultar), ou guardar numa fila local
   que sobe quando o banco voltar.
2. **Notas, despesas e folha gravadas no CSV com o banco fora do ar não sobem
   sozinhas** para o MySQL quando ele volta. Hoje é preciso "Salvar uma cópia"
   e "Trazer a planilha" de novo.
3. **Despesas e folha regravam a tabela inteira a cada salvamento.** Com uma
   pessoa usando por vez, tudo bem. Se duas pessoas editarem ao mesmo tempo
   em computadores diferentes, a última apaga o que a outra gravou.
4. **Estoque sem "ajuste de inventário".** O saldo é tudo o que entrou menos
   tudo o que foi aplicado, desde sempre. Com os anos, vazamento e perda fazem
   o número do sistema se afastar do galpão. Sugestão: uma contagem por safra
   que acerta o saldo.
5. **Nome de produto repetido.** A tabela `insumo` não impede dois cadastros
   com o mesmo nome; com os anos aparecem duplicados e o estoque se divide.
6. **Sem número de versão do banco.** O `testar_conexao` já diz o que falta;
   ao criar tabela ou coluna nova, acrescente em
   `lib/repositories/mysql/conferencia_esquema.dart`.
7. **Fuso horário.** O RDS e a EC2 vêm em UTC: o `data_hora` do histórico fica
   3 horas à frente, e um servidor na EC2 sem `TZ=America/Sao_Paulo` troca o
   dia depois das 21h.
8. **Registro pelo celular (PR 34):** duas aprovações do mesmo lançamento ao
   mesmo tempo criam duas aplicações. Já foi passado para quem cuida do PR 34.

## O que o joao precisa fazer

- **Ligar o backup automático do RDS** (console da AWS > RDS > o banco >
  Modificar > Backup: retenção de 7 dias ou mais) e a **proteção contra
  exclusão**. É o único backup que cobre o banco da folha também.
- Tirar um **snapshot manual** antes de rodar qualquer script no RDS.
- Depois de atualizar o programa: `dart run bin/testar_conexao.dart` e rodar
  os scripts que ele mandar (`dart run tool/aplicar_sql.dart banco/<arquivo>`).
- Uma vez por mês: `dart run tool/copia_de_seguranca.dart /caminho/do/pendrive`.
- Se algo parar de funcionar, olhar `logs/erros.log`.

## Testes contra o MySQL

```
DB_HOST=127.0.0.1 DB_PORT=3306 DB_NAME=caderno_fazenda DB_USER=... \
DB_PASSWORD=... DB_SSL_ENABLED=false dart test -t mysql
```

Os testes de despesas e folha trocam a tabela inteira: só rodam com
`CADERNO_TESTE_PODE_APAGAR=sim`, e isso **nunca** no banco de verdade.
