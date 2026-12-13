CREATE TABLE metodo_experimental (
    id   UUID         NOT NULL DEFAULT gen_random_uuid(),
    nome VARCHAR(100) NOT NULL,

    CONSTRAINT pk_metodo_experimental PRIMARY KEY (id),
    CONSTRAINT uq_metodo_experimental_nome UNIQUE (nome)
);

CREATE TABLE entrada (
    id             UUID         NOT NULL DEFAULT gen_random_uuid(),
    codigo         VARCHAR(12)  NOT NULL,
    titulo         TEXT         NOT NULL,
    data_liberacao DATE         NOT NULL,
    resolucao      NUMERIC(6,3),
    id_metodo      UUID         NOT NULL,

    CONSTRAINT pk_entrada PRIMARY KEY (id),
    CONSTRAINT uq_entrada_codigo UNIQUE (codigo),
    CONSTRAINT ck_entrada_resolucao CHECK (resolucao > 0),
    CONSTRAINT fk_entrada_metodo FOREIGN KEY (id_metodo)
        REFERENCES metodo_experimental (id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
);

CREATE TABLE componente_proteico (
    id                UUID         NOT NULL DEFAULT gen_random_uuid(),
    id_entrada        UUID         NOT NULL,
    numero_componente INTEGER      NOT NULL,
    nome              VARCHAR(255) NOT NULL,
    sequencia         TEXT         NOT NULL,

    CONSTRAINT pk_componente_proteico PRIMARY KEY (id),
    CONSTRAINT uq_componente_entrada_num UNIQUE (id_entrada, numero_componente),
    CONSTRAINT ck_componente_numero CHECK (numero_componente > 0),
    CONSTRAINT fk_componente_entrada FOREIGN KEY (id_entrada)
        REFERENCES entrada (id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

CREATE TABLE cadeia_proteica (
    id                     UUID        NOT NULL DEFAULT gen_random_uuid(),
    id_componente_proteico UUID        NOT NULL,
    cod_cadeia             VARCHAR(10) NOT NULL,
    cod_cadeia_autor       VARCHAR(10),

    CONSTRAINT pk_cadeia_proteica PRIMARY KEY (id),
    CONSTRAINT uq_cadeia_componente_cod UNIQUE (id_componente_proteico, cod_cadeia),
    CONSTRAINT fk_cadeia_componente FOREIGN KEY (id_componente_proteico)
        REFERENCES componente_proteico (id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

CREATE TABLE residuo_de_aminoacido (
    id            UUID    NOT NULL DEFAULT gen_random_uuid(),
    id_cadeia     UUID    NOT NULL,
    pos_sequencia INTEGER NOT NULL,

    CONSTRAINT pk_residuo_de_aminoacido PRIMARY KEY (id),
    CONSTRAINT uq_residuo_cadeia_pos UNIQUE (id_cadeia, pos_sequencia),
    CONSTRAINT ck_residuo_pos CHECK (pos_sequencia > 0),
    CONSTRAINT fk_residuo_cadeia FOREIGN KEY (id_cadeia)
        REFERENCES cadeia_proteica (id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

CREATE TABLE modelo_estrutural (
    id            UUID    NOT NULL DEFAULT gen_random_uuid(),
    id_entrada    UUID    NOT NULL,
    numero_modelo INTEGER NOT NULL,

    CONSTRAINT pk_modelo_estrutural PRIMARY KEY (id),
    CONSTRAINT uq_modelo_entrada_num UNIQUE (id_entrada, numero_modelo),
    CONSTRAINT ck_modelo_numero CHECK (numero_modelo > 0),
    CONSTRAINT fk_modelo_entrada FOREIGN KEY (id_entrada)
        REFERENCES entrada (id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

CREATE TABLE posicao_atomica (
    id                   UUID         NOT NULL DEFAULT gen_random_uuid(),
    id_residuo           UUID         NOT NULL,
    id_modelo_estrutural UUID         NOT NULL,
    id_registro          INTEGER      NOT NULL,
    nome_atomo           VARCHAR(10)  NOT NULL,
    elemento             VARCHAR(2)   NOT NULL,
    cod_alt_pos          CHAR(1),
    coordenada_x         NUMERIC(8,3) NOT NULL,
    coordenada_y         NUMERIC(8,3) NOT NULL,
    coordenada_z         NUMERIC(8,3) NOT NULL,

    CONSTRAINT pk_posicao_atomica PRIMARY KEY (id),
    CONSTRAINT uq_posicao_modelo_registro UNIQUE (id_modelo_estrutural, id_registro),
    CONSTRAINT ck_posicao_registro CHECK (id_registro > 0),
    CONSTRAINT fk_posicao_residuo FOREIGN KEY (id_residuo)
        REFERENCES residuo_de_aminoacido (id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_posicao_modelo FOREIGN KEY (id_modelo_estrutural)
        REFERENCES modelo_estrutural (id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);
