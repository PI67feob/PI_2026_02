-- ============================================================
-- banco/despesas.sql
-- Tabelas da planilha "Controle de despesas da fazenda" no banco.
--
-- Guardam só o que as pessoas digitam na planilha (as abas
-- "Cadastro de contas", "Contas do mês" e "Pagamentos"). As colunas
-- "(automático)" da planilha (situação, falta pagar, dias com o
-- cheque...) são calculadas pelo programa, não ficam aqui.
--
-- Pode rodar mais de uma vez (CREATE TABLE IF NOT EXISTS).
-- Como rodar, na raiz do projeto, com as variáveis DB_* exportadas:
--   dart run tool/aplicar_sql.dart banco/despesas.sql
-- ============================================================

-- Garante que acentos (Variável, Débito, Transferência...) cheguem certos
-- mesmo se o programa que roda o script estiver configurado em latin1
-- (o terminal do mysql num Linux sem locale UTF-8, por exemplo).
SET NAMES utf8mb4;

-- Cada tipo de despesa: Aluguel, Combustível, Compras, Drone...
CREATE TABLE IF NOT EXISTS conta_despesa (
    id_conta_despesa INT          NOT NULL AUTO_INCREMENT,
    nome             VARCHAR(80)  NOT NULL,
    tipo             ENUM('Fixa', 'Variável') NOT NULL DEFAULT 'Variável',
    em_uso           BOOLEAN      NOT NULL DEFAULT TRUE,
    observacao       VARCHAR(255) NOT NULL DEFAULT '',

    CONSTRAINT pk_conta_despesa PRIMARY KEY (id_conta_despesa),
    CONSTRAINT uq_conta_despesa_nome UNIQUE (nome)
);

-- Quanto cada conta custou em um mês e quando vence.
-- O mês fica guardado como o dia 1 dele (2026-10-01 = outubro de 2026).
CREATE TABLE IF NOT EXISTS conta_mes (
    id_conta_mes     INT           NOT NULL AUTO_INCREMENT,
    id_conta_despesa INT           NOT NULL,
    mes_referencia   DATE          NOT NULL,
    valor            DECIMAL(14,2) NOT NULL,
    vencimento       DATE          NULL,
    observacao       VARCHAR(255)  NOT NULL DEFAULT '',

    CONSTRAINT pk_conta_mes PRIMARY KEY (id_conta_mes),
    CONSTRAINT uq_conta_mes UNIQUE (id_conta_despesa, mes_referencia),
    CONSTRAINT fk_contames_conta
        FOREIGN KEY (id_conta_despesa) REFERENCES conta_despesa (id_conta_despesa),
    CONSTRAINT ck_contames_valor CHECK (valor >= 0),
    CONSTRAINT ck_contames_dia1 CHECK (DAY(mes_referencia) = 1)
);

-- Cada pagamento (cheque, pix, boleto...) de uma conta do mês.
CREATE TABLE IF NOT EXISTS pagamento_despesa (
    id_pagamento_despesa INT           NOT NULL AUTO_INCREMENT,
    id_conta_mes         INT           NOT NULL,
    forma                ENUM('Boleto', 'Débito automático', 'Transferência',
                              'Pix', 'Cheque') NOT NULL,
    valor                DECIMAL(14,2) NOT NULL,
    data_pagamento       DATE          NULL,   -- ou da entrega do cheque
    numero_cheque        VARCHAR(20)   NULL,
    quem_recebeu         VARCHAR(120)  NOT NULL DEFAULT '',
    data_desconto        DATE          NULL,   -- dia em que o cheque caiu
    observacao           VARCHAR(255)  NOT NULL DEFAULT '',

    CONSTRAINT pk_pagamento_despesa PRIMARY KEY (id_pagamento_despesa),
    CONSTRAINT fk_pagamento_contames
        FOREIGN KEY (id_conta_mes) REFERENCES conta_mes (id_conta_mes)
        ON DELETE CASCADE,
    CONSTRAINT ck_pagamento_valor CHECK (valor >= 0),
    -- Número e dia do desconto só fazem sentido em cheque.
    CONSTRAINT ck_pagamento_cheque CHECK (
        forma = 'Cheque' OR (numero_cheque IS NULL AND data_desconto IS NULL)
    ),

    -- Achar um cheque pelo número e listar os que ainda não caíram.
    INDEX idx_pagamento_cheque (numero_cheque),
    INDEX idx_pagamento_desconto (forma, data_desconto)
);
