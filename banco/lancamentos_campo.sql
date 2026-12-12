-- ============================================================
-- Registro de aplicações pelo celular (lib/campo/)
--
-- O trabalhador anota a aplicação no celular e ela fica aqui,
-- PENDENTE, até o administrador aprovar. Só a aprovação grava
-- em aplicacao / aplicacao_talhao / aplicacao_insumo, que são
-- as tabelas lidas pelo estoque, pelo desperdício e pelo BI.
--
-- Pode rodar mais de uma vez (CREATE TABLE IF NOT EXISTS).
-- Rodar depois de schema.sql, na raiz do projeto, com o .env:
--   dart run tool/aplicar_sql.dart banco/lancamentos_campo.sql
-- ============================================================

SET NAMES utf8mb4;

-- ------------------------------------------------------------
-- USUARIO_CAMPO: quem usa o registro pelo celular.
-- segredo_hash = PBKDF2 do PIN (trabalhador) ou da senha
-- (administrador); o PIN e a senha nunca são gravados.
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS usuario_campo (
    id_usuario_campo   INT           NOT NULL AUTO_INCREMENT,
    nome               VARCHAR(80)   NOT NULL,
    papel              ENUM('trabalhador', 'administrador') NOT NULL,
    segredo_hash       VARCHAR(200)  NOT NULL,
    ativo              BOOLEAN       NOT NULL DEFAULT TRUE,
    tentativas_erradas INT           NOT NULL DEFAULT 0,
    bloqueado_ate      DATETIME      NULL,
    bloqueios          INT           NOT NULL DEFAULT 0,
    versao_sessao      INT           NOT NULL DEFAULT 1,

    CONSTRAINT pk_usuario_campo PRIMARY KEY (id_usuario_campo),
    CONSTRAINT uq_usuario_campo_nome UNIQUE (nome)
);

-- ------------------------------------------------------------
-- LANCAMENTO_CAMPO: a aplicação como veio do celular.
-- codigo = gerado no celular; impede gravar duas vezes quando
-- o sinal cai no meio do envio e o celular manda de novo.
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS lancamento_campo (
    id_lancamento_campo INT           NOT NULL AUTO_INCREMENT,
    codigo              VARCHAR(64)   NOT NULL,
    id_usuario_campo    INT           NOT NULL,
    data_aplicacao      DATE          NOT NULL,
    id_area             INT           NULL,
    area_outro          VARCHAR(120)  NULL,
    id_operacao         INT           NULL,
    operacao_outro      VARCHAR(120)  NULL,
    id_aplicador        INT           NULL,
    aplicador_outro     VARCHAR(120)  NULL,
    talhao_outro        VARCHAR(120)  NULL,
    trabalhador_outro   VARCHAR(120)  NULL,
    tanques             DECIMAL(8,2)  NULL,
    horas_ate_chuva     DECIMAL(6,2)  NULL,
    observacao          VARCHAR(255)  NULL,
    enviado_em          DATETIME      NOT NULL,
    situacao            ENUM('pendente', 'aprovado', 'recusado')
                                      NOT NULL DEFAULT 'pendente',
    motivo_recusa       VARCHAR(255)  NULL,
    decidido_por        INT           NULL,
    decidido_em         DATETIME      NULL,
    id_aplicacao        INT           NULL,

    CONSTRAINT pk_lancamento_campo PRIMARY KEY (id_lancamento_campo),
    CONSTRAINT uq_lancamento_campo_codigo UNIQUE (codigo),
    CONSTRAINT fk_lancamento_usuario
        FOREIGN KEY (id_usuario_campo)
        REFERENCES usuario_campo (id_usuario_campo),
    CONSTRAINT fk_lancamento_area
        FOREIGN KEY (id_area) REFERENCES area (id_area),
    CONSTRAINT fk_lancamento_operacao
        FOREIGN KEY (id_operacao) REFERENCES operacao (id_operacao),
    CONSTRAINT fk_lancamento_aplicador
        FOREIGN KEY (id_aplicador) REFERENCES aplicador (id_aplicador),
    CONSTRAINT fk_lancamento_decidido_por
        FOREIGN KEY (decidido_por)
        REFERENCES usuario_campo (id_usuario_campo),
    CONSTRAINT fk_lancamento_aplicacao
        FOREIGN KEY (id_aplicacao) REFERENCES aplicacao (id_aplicacao)
        ON DELETE SET NULL,
    CONSTRAINT ck_lancamento_operacao
        CHECK (id_operacao IS NOT NULL OR operacao_outro IS NOT NULL),
    CONSTRAINT ck_lancamento_tanques CHECK (tanques IS NULL OR tanques > 0),
    CONSTRAINT ck_lancamento_chuva
        CHECK (horas_ate_chuva IS NULL OR horas_ate_chuva >= 0),
    INDEX ix_lancamento_campo_situacao (situacao, id_lancamento_campo)
);

-- Campos "_outro": o que o trabalhador escreveu quando a área,
-- o talhão, o trabalho, o equipamento ou a pessoa não estava na
-- lista do celular. O administrador liga ao cadastro (ou
-- cadastra) antes de aprovar.

-- ------------------------------------------------------------
-- LANCAMENTO_CAMPO_TALHAO: talhões do lançamento (N:N).
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS lancamento_campo_talhao (
    id_lancamento_campo INT NOT NULL,
    id_talhao           INT NOT NULL,

    CONSTRAINT pk_lancamento_campo_talhao
        PRIMARY KEY (id_lancamento_campo, id_talhao),
    CONSTRAINT fk_lctalhao_lancamento
        FOREIGN KEY (id_lancamento_campo)
        REFERENCES lancamento_campo (id_lancamento_campo)
        ON DELETE CASCADE,
    CONSTRAINT fk_lctalhao_talhao
        FOREIGN KEY (id_talhao) REFERENCES talhao (id_talhao)
);

-- ------------------------------------------------------------
-- LANCAMENTO_CAMPO_APLICADOR: equipamentos do lançamento (N:N).
-- Uma operação no campo pode usar mais de um aplicador.
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS lancamento_campo_aplicador (
    id_lancamento_campo INT NOT NULL,
    id_aplicador        INT NOT NULL,

    CONSTRAINT pk_lancamento_campo_aplicador
        PRIMARY KEY (id_lancamento_campo, id_aplicador),
    CONSTRAINT fk_lcaplicador_lancamento
        FOREIGN KEY (id_lancamento_campo)
        REFERENCES lancamento_campo (id_lancamento_campo)
        ON DELETE CASCADE,
    CONSTRAINT fk_lcaplicador_aplicador
        FOREIGN KEY (id_aplicador) REFERENCES aplicador (id_aplicador)
);

-- ------------------------------------------------------------
-- LANCAMENTO_CAMPO_TRABALHADOR: quem aplicou (N:N). Uma operação
-- pode ter mais de uma pessoa; quem enviou sempre está aqui.
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS lancamento_campo_trabalhador (
    id_lancamento_campo INT NOT NULL,
    id_usuario_campo    INT NOT NULL,

    CONSTRAINT pk_lancamento_campo_trabalhador
        PRIMARY KEY (id_lancamento_campo, id_usuario_campo),
    CONSTRAINT fk_lctrab_lancamento
        FOREIGN KEY (id_lancamento_campo)
        REFERENCES lancamento_campo (id_lancamento_campo)
        ON DELETE CASCADE,
    CONSTRAINT fk_lctrab_usuario
        FOREIGN KEY (id_usuario_campo)
        REFERENCES usuario_campo (id_usuario_campo)
);

-- ------------------------------------------------------------
-- LANCAMENTO_CAMPO_ITEM: produtos e quanto foi gasto no total.
-- id_insumo fica vazio quando o produto ainda não estava no
-- cadastro; aí produto_outro guarda o nome que o trabalhador
-- escreveu, e o administrador resolve antes de aprovar.
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS lancamento_campo_item (
    id_lancamento_campo_item INT           NOT NULL AUTO_INCREMENT,
    id_lancamento_campo      INT           NOT NULL,
    id_insumo                INT           NULL,
    produto_outro            VARCHAR(80)   NULL,
    quantidade               DECIMAL(10,3) NOT NULL,
    unidade                  ENUM('L', 'mL', 'kg', 'g') NOT NULL,

    CONSTRAINT pk_lancamento_campo_item
        PRIMARY KEY (id_lancamento_campo_item),
    CONSTRAINT fk_lcitem_lancamento
        FOREIGN KEY (id_lancamento_campo)
        REFERENCES lancamento_campo (id_lancamento_campo)
        ON DELETE CASCADE,
    CONSTRAINT fk_lcitem_insumo
        FOREIGN KEY (id_insumo) REFERENCES insumo (id_insumo),
    CONSTRAINT ck_lcitem_quantidade CHECK (quantidade > 0),
    CONSTRAINT ck_lcitem_produto
        CHECK (id_insumo IS NOT NULL OR produto_outro IS NOT NULL)
);
