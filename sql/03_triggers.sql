-- Cada posição atômica deve estar associada a um único resíduo e a um único
-- modelo estrutural. Ambos devem pertencer à mesma entrada PDB.

CREATE OR REPLACE FUNCTION fn_validar_mesma_entrada_posicao_atomica()
RETURNS TRIGGER AS $$
DECLARE
    v_entrada_residuo UUID;
    v_entrada_modelo  UUID;
BEGIN
    SELECT cp.id_entrada
      INTO v_entrada_residuo
      FROM residuo_de_aminoacido r
      JOIN cadeia_proteica c
        ON c.id = r.id_cadeia
      JOIN componente_proteico cp
        ON cp.id = c.id_componente_proteico
     WHERE r.id = NEW.id_residuo;

    SELECT m.id_entrada
      INTO v_entrada_modelo
      FROM modelo_estrutural m
     WHERE m.id = NEW.id_modelo_estrutural;

    IF v_entrada_residuo IS NOT NULL
       AND v_entrada_modelo IS NOT NULL
       AND v_entrada_residuo <> v_entrada_modelo THEN
        RAISE EXCEPTION
            'Violação da Regra de Negócio 4: o resíduo (%) pertence à entrada (%), mas o modelo estrutural (%) pertence à entrada (%).',
            NEW.id_residuo, v_entrada_residuo, NEW.id_modelo_estrutural, v_entrada_modelo
            USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_validar_mesma_entrada_posicao_atomica ON posicao_atomica;

CREATE TRIGGER trg_validar_mesma_entrada_posicao_atomica
    BEFORE INSERT OR UPDATE OF id_residuo, id_modelo_estrutural
    ON posicao_atomica
    FOR EACH ROW
    EXECUTE FUNCTION fn_validar_mesma_entrada_posicao_atomica();
