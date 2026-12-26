-- ============================================================
-- SISTEMA DE CONTROLE DE ESTOQUE - VERSÃO 1
-- Banco de dados: PostgreSQL
-- Um banco independente por empresa.
-- ============================================================


-- ============================================================
-- 1. PRODUTO
-- ============================================================

CREATE TABLE produto (
    id_produto BIGINT GENERATED ALWAYS AS IDENTITY,
    codigo VARCHAR(50) NOT NULL,
    nome VARCHAR(150) NOT NULL,
    unidade VARCHAR(20) NOT NULL,
    tipo VARCHAR(30) NOT NULL,
    estoque_minimo NUMERIC(15,3) NOT NULL DEFAULT 0,
    ativo BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_produto
        PRIMARY KEY (id_produto),

    -- Cada produto deve possuir um código exclusivo.
    CONSTRAINT uq_produto_codigo
        UNIQUE (codigo),

    -- Limita os tipos de produto permitidos.
    CONSTRAINT ck_produto_tipo
        CHECK (tipo IN ('CONSUMIVEL', 'MATERIAL_PRODUCAO')),

    -- O estoque mínimo não pode ser negativo.
    CONSTRAINT ck_produto_estoque_minimo
        CHECK (estoque_minimo >= 0),

    -- Código sempre preenchido, em maiúsculas e sem espaços nas pontas.
    CONSTRAINT ck_produto_codigo
        CHECK (codigo = UPPER(TRIM(codigo)) AND codigo <> '')
);


-- ============================================================
-- 2. SETOR
-- ============================================================

CREATE TABLE setor (
    id_setor BIGINT GENERATED ALWAYS AS IDENTITY,
    nome VARCHAR(100) NOT NULL,
    ativo BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT pk_setor
        PRIMARY KEY (id_setor),

    -- Impede setores com nomes duplicados.
    CONSTRAINT uq_setor_nome
        UNIQUE (nome)
);


-- ============================================================
-- 3. USUARIO
-- ============================================================

CREATE TABLE usuario (
    id_usuario BIGINT GENERATED ALWAYS AS IDENTITY,
    id_setor BIGINT NOT NULL,
    nome VARCHAR(150) NOT NULL,
    login VARCHAR(80) NOT NULL,
    senha_hash VARCHAR(255) NOT NULL,
    perfil VARCHAR(20) NOT NULL,
    ativo BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_usuario
        PRIMARY KEY (id_usuario),

    -- Cada login deve ser exclusivo.
    CONSTRAINT uq_usuario_login
        UNIQUE (login),

    -- Todo usuário deve estar vinculado a um setor.
    CONSTRAINT fk_usuario_setor
        FOREIGN KEY (id_setor)
        REFERENCES setor (id_setor)
        ON DELETE RESTRICT,

    -- Limita os perfis disponíveis.
    CONSTRAINT ck_usuario_perfil
        CHECK (perfil IN ('OPERADOR', 'ESTOQUISTA', 'GESTOR'))
);


-- ============================================================
-- 4. CONFIGURACAO
-- ============================================================

CREATE TABLE configuracao (
    id_configuracao SMALLINT NOT NULL DEFAULT 1,
    usa_op BOOLEAN NOT NULL DEFAULT FALSE,
    prazo_aviso_gestor_horas INTEGER NOT NULL DEFAULT 24,

    CONSTRAINT pk_configuracao
        PRIMARY KEY (id_configuracao),

    -- Permite somente uma identificação para a configuração.
    CONSTRAINT ck_configuracao_unica
        CHECK (id_configuracao = 1),

    -- O prazo não pode ser negativo.
    CONSTRAINT ck_configuracao_prazo
        CHECK (prazo_aviso_gestor_horas >= 0)
);

-- Cria a configuração inicial da empresa.
INSERT INTO configuracao (
    id_configuracao,
    usa_op,
    prazo_aviso_gestor_horas
)
VALUES (
    1,
    FALSE,
    24
);


-- ============================================================
-- 5. ENVIO
-- ============================================================

CREATE TABLE envio (
    id_envio BIGINT GENERATED ALWAYS AS IDENTITY,
    id_usuario BIGINT NOT NULL,
    confirmado_em TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_envio
        PRIMARY KEY (id_envio),

    -- Identifica o usuário responsável pelo envio.
    CONSTRAINT fk_envio_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES usuario (id_usuario)
        ON DELETE RESTRICT
);


-- ============================================================
-- 6. MOVIMENTACAO
-- ============================================================

CREATE TABLE movimentacao (
    id_movimentacao BIGINT GENERATED ALWAYS AS IDENTITY,
    id_envio BIGINT NOT NULL,
    id_produto BIGINT NOT NULL,

    id_setor_destino BIGINT,
    numero_op VARCHAR(50),

    id_saida_origem BIGINT,
    id_movimentacao_estornada BIGINT,

    tipo VARCHAR(20) NOT NULL,
    quantidade NUMERIC(15,3) NOT NULL,
    motivo TEXT,

    criado_em TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_movimentacao
        PRIMARY KEY (id_movimentacao),

    -- Toda movimentação pertence a um envio confirmado.
    CONSTRAINT fk_movimentacao_envio
        FOREIGN KEY (id_envio)
        REFERENCES envio (id_envio)
        ON DELETE RESTRICT,

    -- Toda movimentação pertence a um produto existente.
    CONSTRAINT fk_movimentacao_produto
        FOREIGN KEY (id_produto)
        REFERENCES produto (id_produto)
        ON DELETE RESTRICT,

    -- O setor de destino deve existir.
    CONSTRAINT fk_movimentacao_setor
        FOREIGN KEY (id_setor_destino)
        REFERENCES setor (id_setor)
        ON DELETE RESTRICT,

    -- A devolução deve apontar para uma movimentação original.
    -- A função transacional validará se ela é uma saída.
    CONSTRAINT fk_movimentacao_saida_origem
        FOREIGN KEY (id_saida_origem, id_produto)
        REFERENCES movimentacao (id_movimentacao, id_produto)
        ON DELETE RESTRICT,

    -- O estorno deve apontar para uma movimentação do mesmo produto.
    CONSTRAINT fk_movimentacao_estornada
        FOREIGN KEY (id_movimentacao_estornada, id_produto)
        REFERENCES movimentacao (id_movimentacao, id_produto)
        ON DELETE RESTRICT,

    -- Permite referenciar uma movimentação e seu produto conjuntamente.
    CONSTRAINT uq_movimentacao_produto
        UNIQUE (id_movimentacao, id_produto),

    -- Limita os tipos de movimentação permitidos.
    CONSTRAINT ck_movimentacao_tipo
        CHECK (
            tipo IN (
                'ENTRADA',
                'SAIDA',
                'DEVOLUCAO',
                'AJUSTE',
                'ESTORNO'
            )
        ),

    -- Define o sinal permitido para cada tipo.
    CONSTRAINT ck_movimentacao_sinal
        CHECK (
            (tipo IN ('ENTRADA', 'DEVOLUCAO') AND quantidade > 0)
            OR
            (tipo = 'SAIDA' AND quantidade < 0)
            OR
            (tipo IN ('AJUSTE', 'ESTORNO') AND quantidade <> 0)
        ),

    -- Saída exige exatamente um destino: setor ou OP.
    -- Os demais tipos não podem possuir destino.
    CONSTRAINT ck_movimentacao_destino
        CHECK (
            (
                tipo = 'SAIDA'
                AND (
                    (id_setor_destino IS NOT NULL AND numero_op IS NULL)
                    OR
                    (id_setor_destino IS NULL AND numero_op IS NOT NULL)
                )
            )
            OR
            (
                tipo <> 'SAIDA'
                AND id_setor_destino IS NULL
                AND numero_op IS NULL
            )
        ),

    -- Se houver OP, ela não pode estar em branco.
    CONSTRAINT ck_movimentacao_op
        CHECK (numero_op IS NULL OR TRIM(numero_op) <> ''),

    -- Somente devoluções podem apontar para uma saída original.
    CONSTRAINT ck_movimentacao_devolucao
        CHECK (
            (tipo = 'DEVOLUCAO' AND id_saida_origem IS NOT NULL)
            OR
            (tipo <> 'DEVOLUCAO' AND id_saida_origem IS NULL)
        ),

    -- Somente estornos podem apontar para a movimentação estornada.
    CONSTRAINT ck_movimentacao_estorno
        CHECK (
            (tipo = 'ESTORNO' AND id_movimentacao_estornada IS NOT NULL)
            OR
            (tipo <> 'ESTORNO' AND id_movimentacao_estornada IS NULL)
        ),

    -- Ajustes e estornos exigem justificativa.
    CONSTRAINT ck_movimentacao_motivo
        CHECK (
            tipo NOT IN ('AJUSTE', 'ESTORNO')
            OR (
                motivo IS NOT NULL
                AND LENGTH(TRIM(motivo)) > 0
            )
        )
);


-- ============================================================
-- 7. AVISO_ESTOQUE_MINIMO
-- ============================================================

CREATE TABLE aviso_estoque_minimo (
    id_aviso BIGINT GENERATED ALWAYS AS IDENTITY,
    id_produto BIGINT NOT NULL,

    aberto_em TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    visto_em TIMESTAMPTZ,
    visto_por BIGINT,

    sinalizado_compras_em TIMESTAMPTZ,
    sinalizado_compras_por BIGINT,

    encerrado_em TIMESTAMPTZ,

    CONSTRAINT pk_aviso_estoque_minimo
        PRIMARY KEY (id_aviso),

    -- O aviso pertence a um produto existente.
    CONSTRAINT fk_aviso_produto
        FOREIGN KEY (id_produto)
        REFERENCES produto (id_produto)
        ON DELETE RESTRICT,

    -- Identifica quem visualizou o aviso.
    CONSTRAINT fk_aviso_visto_por
        FOREIGN KEY (visto_por)
        REFERENCES usuario (id_usuario)
        ON DELETE RESTRICT,

    -- Identifica quem sinalizou o aviso a compras.
    CONSTRAINT fk_aviso_sinalizado_por
        FOREIGN KEY (sinalizado_compras_por)
        REFERENCES usuario (id_usuario)
        ON DELETE RESTRICT,

    -- Data e usuário da visualização devem existir juntos.
    CONSTRAINT ck_aviso_visualizacao
        CHECK (
            (visto_em IS NULL AND visto_por IS NULL)
            OR
            (visto_em IS NOT NULL AND visto_por IS NOT NULL)
        ),

    -- Data e usuário da sinalização devem existir juntos.
    CONSTRAINT ck_aviso_sinalizacao
        CHECK (
            (
                sinalizado_compras_em IS NULL
                AND sinalizado_compras_por IS NULL
            )
            OR
            (
                sinalizado_compras_em IS NOT NULL
                AND sinalizado_compras_por IS NOT NULL
            )
        ),

    -- O encerramento não pode anteceder a abertura.
    CONSTRAINT ck_aviso_encerramento
        CHECK (
            encerrado_em IS NULL
            OR encerrado_em >= aberto_em
        )
);


-- ============================================================
-- 8. INDICES
-- ============================================================

-- Acelera a consulta do histórico de movimentações por produto.
CREATE INDEX idx_movimentacao_produto
    ON movimentacao (id_produto);

-- Acelera a consulta das movimentações de cada envio.
CREATE INDEX idx_movimentacao_envio
    ON movimentacao (id_envio);

-- Acelera a localização das devoluções de uma saída.
CREATE INDEX idx_movimentacao_saida_origem
    ON movimentacao (id_saida_origem)
    WHERE id_saida_origem IS NOT NULL;

-- Impede que uma movimentação seja estornada mais de uma vez.
CREATE UNIQUE INDEX uq_movimentacao_estorno_unico
    ON movimentacao (id_movimentacao_estornada)
    WHERE id_movimentacao_estornada IS NOT NULL;

-- Garante no máximo um aviso aberto por produto.
CREATE UNIQUE INDEX uq_aviso_produto_aberto
    ON aviso_estoque_minimo (id_produto)
    WHERE encerrado_em IS NULL;

-- Acelera a consulta de avisos abertos.
CREATE INDEX idx_aviso_aberto
    ON aviso_estoque_minimo (aberto_em)
    WHERE encerrado_em IS NULL;

-- Acelera a consulta de movimentações por data.
CREATE INDEX idx_movimentacao_criado_em
    ON movimentacao (criado_em);

-- ============================================================
-- FIM DA ESTRUTURA DO BANCO - VERSÃO 1
-- ============================================================
