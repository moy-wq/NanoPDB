CREATE INDEX idx_entrada_id_metodo
    ON entrada (id_metodo);

CREATE INDEX idx_componente_id_entrada
    ON componente_proteico (id_entrada);

CREATE INDEX idx_cadeia_id_componente
    ON cadeia_proteica (id_componente_proteico);

CREATE INDEX idx_residuo_id_cadeia
    ON residuo_de_aminoacido (id_cadeia);

CREATE INDEX idx_modelo_id_entrada
    ON modelo_estrutural (id_entrada);

CREATE INDEX idx_posicao_id_residuo
    ON posicao_atomica (id_residuo);

CREATE INDEX idx_posicao_id_modelo
    ON posicao_atomica (id_modelo_estrutural);

CREATE INDEX idx_posicao_elemento_atomo
    ON posicao_atomica (elemento, nome_atomo);
