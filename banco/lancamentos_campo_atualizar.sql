-- ============================================================
-- Atualiza as tabelas do registro pelo celular para a versão
-- com "Outros", Área -> Talhão e mais de uma pessoa aplicando.
--
-- Rode SÓ se você já tinha rodado uma versão antiga de
-- banco/lancamentos_campo.sql (antes de 12/12/2026). Banco novo:
-- rode só lancamentos_campo.sql, que já vem completo.
--
-- Rode uma vez só. Se aparecer "Duplicate column name", o banco
-- já estava atualizado e não precisa fazer mais nada.
--   dart run tool/aplicar_sql.dart banco/lancamentos_campo_atualizar.sql
-- Antes, tire um snapshot do RDS (console da AWS).
-- ============================================================

SET NAMES utf8mb4;

ALTER TABLE lancamento_campo
    MODIFY id_operacao  INT NULL,
    MODIFY id_aplicador INT NULL,
    ADD COLUMN id_area           INT          NULL AFTER data_aplicacao,
    ADD COLUMN area_outro        VARCHAR(120) NULL AFTER id_area,
    ADD COLUMN operacao_outro    VARCHAR(120) NULL AFTER id_operacao,
    ADD COLUMN aplicador_outro   VARCHAR(120) NULL AFTER id_aplicador,
    ADD COLUMN talhao_outro      VARCHAR(120) NULL AFTER aplicador_outro,
    ADD COLUMN trabalhador_outro VARCHAR(120) NULL AFTER talhao_outro,
    ADD CONSTRAINT fk_lancamento_area
        FOREIGN KEY (id_area) REFERENCES area (id_area),
    ADD CONSTRAINT ck_lancamento_operacao
        CHECK (id_operacao IS NOT NULL OR operacao_outro IS NOT NULL);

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

-- Lançamentos antigos: quem enviou também aplicou; o equipamento
-- da coluna antiga vai para a tabela N:N.
INSERT IGNORE INTO lancamento_campo_trabalhador
    (id_lancamento_campo, id_usuario_campo)
SELECT id_lancamento_campo, id_usuario_campo FROM lancamento_campo;

INSERT IGNORE INTO lancamento_campo_aplicador
    (id_lancamento_campo, id_aplicador)
SELECT id_lancamento_campo, id_aplicador FROM lancamento_campo
WHERE id_aplicador IS NOT NULL;
