# Despesas e cheques (planilha "Controle de despesas da fazenda" dentro do Caderno)

A planilha de despesas da fazenda (contas do mês, pagamentos e cheques) agora pode ser
consultada e alimentada pelo Caderno de Campo.

## Como abrir

| Comando | O que abre |
|---|---|
| `dart run bin/caderno.dart` | Menu completo do Caderno. A opção **13** é "Despesas e cheques". |
| `dart run bin/caderno.dart --mysql` | O mesmo, lendo e gravando no MySQL da AWS (configurado no `.env`). |

Sem `--mysql`, ou com o banco fora do ar, as despesas ficam em três arquivos na pasta
`dados/despesas/` (mesmas colunas das abas da planilha; abrem no Excel). A pasta `dados/`
não vai para o git.

Para usar o MySQL, crie as tabelas uma vez:

```
dart run tool/aplicar_sql.dart banco/despesas.sql
```

## Primeira vez

1. Na planilha, em cada aba **Cadastro de contas**, **Contas do mês** e **Pagamentos**:
   Arquivo > Fazer download > Valores separados por vírgula (.csv).
2. No menu de despesas, opção **9** ("Trazer a planilha do Google"), e digite o caminho de
   cada arquivo, um por vez. O programa descobre sozinho de qual aba é cada um.
3. Ele mostra quantas linhas leu, as que pulou (e por quê) e pergunta antes de trocar.

As colunas "(automático)" da planilha não são lidas: o Caderno calcula tudo de novo, do
mesmo jeito que as fórmulas.

## As opções do menu

1. **Cheques aguardando desconto**: do mais antigo para o mais novo, com quantos dias
   cada um está parado. `!` passa de 30 dias, `!!` passa de 60.
2. **Dar baixa em cheque**: digita o número, confere o valor do extrato e informa o dia
   em que caiu. Se o valor do extrato for diferente, pergunta antes (pode ser outro
   cheque).
3. **Despesas do mês**: cada conta com valor, pago, falta pagar e situação (Paga, Paga
   em parte, Paga a mais, Vencida, Em aberto).
4. **Contas atrasadas e vencendo nos próximos 7 dias**.
5. **Comparativo mês a mês**: por conta e por tipo, pelo mês em que o dinheiro saiu do
   banco. Cheque só entra no mês em que foi descontado; os que ainda não caíram aparecem
   separados.
6. **Lançar conta do mês**. Se a conta já existe no mês, oferece somar o valor.
7. **Lançar pagamento ou cheque**. Segue as regras que o chat de planilhas usava:
   - nº de cheque repetido: mostra o outro e pergunta;
   - data sem ano (`05/12`): pergunta se é do ano atual;
   - o mês da conta começa no mês da data do pagamento;
   - sem a linha em "Contas do mês": oferece criar com o valor do pagamento e
     vencimento na data;
   - pagamentos passando o valor da conta: oferece aumentar o valor da conta.
8. **Cadastro de contas**: lista e cadastra conta nova (agrupada por tipo de gasto, não
   uma por pessoa).
9. **Trazer a planilha do Google** (CSV).
10. **Salvar uma cópia para a planilha** (três CSVs, com as colunas automáticas
    preenchidas só para conferir).
11. **Conferir erros**: cheque repetido, cheque sem número, pagamento sem conta do mês,
    conta fora do cadastro, pago a mais, cheque parado há mais de 60 dias...

## Quem manda: a planilha ou o Caderno?

Por enquanto a planilha do Google continua sendo a oficial (é onde se lança pelo celular).
O jeito seguro é: lançar na planilha, trazer para o Caderno e consultar aqui. Se lançar no
Caderno, salve a cópia (opção 10) e leve as colunas que não são automáticas para a
planilha, senão a próxima vez que trouxer a planilha apaga o que foi lançado só aqui.

## Arquivos

- `lib/despesas/modelos_despesas.dart`: conta, conta do mês, pagamento, mês (competência).
- `lib/despesas/consultas_despesas.dart`: as contas das fórmulas (situação, cheques,
  vencimentos, comparativo, conferência).
- `lib/despesas/planilha_despesas_csv.dart`: leitura e escrita dos CSVs das abas.
- `lib/despesas/despesas_repository.dart` e `despesas_repository_mysql.dart`: memória,
  arquivo e MySQL.
- `lib/cli/menu_despesas.dart`: o menu.
- `banco/despesas.sql`: tabelas `conta_despesa`, `conta_mes` e `pagamento_despesa`.
- Testes em `test/despesas/` e `test/cli/menu_despesas_test.dart` (dados inventados).
