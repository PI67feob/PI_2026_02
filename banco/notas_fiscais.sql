-- ============================================================
-- banco/notas_fiscais.sql
-- Tabela da planilha de notas fiscais ("Nf 2026") dentro do banco.
--
-- Uma linha = um produto comprado em uma nota, com as mesmas colunas
-- da planilha do Google. Guarda TODAS as compras da fazenda (insumo,
-- gasolina, peças, EPI...). As tabelas compra/item_compra continuam
-- como estão: elas são o recorte de insumos de aplicação.
--
-- Pode rodar mais de uma vez (CREATE TABLE IF NOT EXISTS).
-- Como rodar, na raiz do projeto, com as variáveis DB_* exportadas:
--   dart run tool/aplicar_sql.dart banco/notas_fiscais.sql
-- ============================================================

-- Garante que acentos (Variável, Débito, Transferência...) cheguem certos
-- mesmo se o programa que roda o script estiver configurado em latin1
-- (o terminal do mysql num Linux sem locale UTF-8, por exemplo).
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS nota_fiscal_item (
    id_nota_fiscal_item INT           NOT NULL AUTO_INCREMENT,
    produto             VARCHAR(150)  NOT NULL,
    data_compra         DATE          NULL,
    quantidade          DECIMAL(14,4) NULL,
    unidade             VARCHAR(20)   NOT NULL DEFAULT 'Unidade',
    especie             VARCHAR(60)   NOT NULL DEFAULT '',
    descricao           VARCHAR(80)   NOT NULL DEFAULT '',
    loja                VARCHAR(120)  NOT NULL DEFAULT '',
    numero_nf           VARCHAR(50)   NOT NULL DEFAULT '',
    valor_unidade       DECIMAL(14,2) NULL,
    valor_total         DECIMAL(14,2) NULL,
    origem              VARCHAR(40)   NOT NULL DEFAULT 'Nota fiscal',
    link                VARCHAR(500)  NOT NULL DEFAULT '',

    CONSTRAINT pk_nota_fiscal_item PRIMARY KEY (id_nota_fiscal_item),
    CONSTRAINT ck_nfi_quantidade CHECK (quantidade IS NULL OR quantidade >= 0),
    CONSTRAINT ck_nfi_valor_total CHECK (valor_total IS NULL OR valor_total >= 0),
    CONSTRAINT ck_nfi_valor_unidade CHECK (valor_unidade IS NULL OR valor_unidade >= 0),

    -- Índices das consultas (por período, por loja/nota, por produto).
    INDEX idx_nfi_data (data_compra),
    INDEX idx_nfi_nota (loja, numero_nf),
    INDEX idx_nfi_produto (produto)
);
