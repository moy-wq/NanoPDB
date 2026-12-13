-- =============================================================================
-- Nano PDB - Modelo Físico em PostgreSQL (13+)
-- tests/test_constraints.sql: Validação das restrições e regras de negócio
-- =============================================================================
-- Execução (via Docker):
--   docker compose exec -T db psql -U nanopdb_user -d nanopdb -v ON_ERROR_STOP=1 < tests/test_constraints.sql
--
-- Todos os testes rodam dentro de uma transação com ROLLBACK ao final,
-- garantindo que nenhum dado de teste permaneça no banco.
-- =============================================================================

BEGIN;

DO $$
DECLARE
    v_metodo_usado   UUID;
    v_metodo_livre   UUID;
    v_entrada_a      UUID;
    v_entrada_b      UUID;
    v_comp_a         UUID;
    v_comp_b         UUID;
    v_cad_a          UUID;
    v_cad_b          UUID;
    v_res_a          UUID;
    v_res_b          UUID;
    v_mod_a          UUID;
    v_mod_b          UUID;
    v_pos_a          UUID;
    v_count          INTEGER;
    v_passed         INTEGER := 0;
BEGIN
    -- -------------------------------------------------------------------------
    -- Setup isolado de dados para os testes
    -- -------------------------------------------------------------------------
    INSERT INTO metodo_experimental (nome)
    VALUES ('__TEST_METODO_USADO__')
    RETURNING id INTO v_metodo_usado;

    INSERT INTO metodo_experimental (nome)
    VALUES ('__TEST_METODO_LIVRE__')
    RETURNING id INTO v_metodo_livre;

    INSERT INTO entrada (codigo, titulo, data_liberacao, resolucao, id_metodo)
    VALUES ('__TEST_A__', 'Entrada de teste A', '2026-01-01', 1.500, v_metodo_usado)
    RETURNING id INTO v_entrada_a;

    INSERT INTO entrada (codigo, titulo, data_liberacao, resolucao, id_metodo)
    VALUES ('__TEST_B__', 'Entrada de teste B', '2026-01-02', NULL, v_metodo_usado)
    RETURNING id INTO v_entrada_b;

    INSERT INTO componente_proteico (id_entrada, numero_componente, nome, sequencia)
    VALUES (v_entrada_a, 1, 'Componente A', 'MKT')
    RETURNING id INTO v_comp_a;

    INSERT INTO componente_proteico (id_entrada, numero_componente, nome, sequencia)
    VALUES (v_entrada_b, 1, 'Componente B', 'GAV')
    RETURNING id INTO v_comp_b;

    INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia, cod_cadeia_autor)
    VALUES (v_comp_a, 'A', 'A')
    RETURNING id INTO v_cad_a;

    INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia, cod_cadeia_autor)
    VALUES (v_comp_b, 'A', 'A')
    RETURNING id INTO v_cad_b;

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_a, 1)
    RETURNING id INTO v_res_a;

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_b, 1)
    RETURNING id INTO v_res_b;

    INSERT INTO modelo_estrutural (id_entrada, numero_modelo)
    VALUES (v_entrada_a, 1)
    RETURNING id INTO v_mod_a;

    INSERT INTO modelo_estrutural (id_entrada, numero_modelo)
    VALUES (v_entrada_b, 1)
    RETURNING id INTO v_mod_b;

    INSERT INTO posicao_atomica (
        id_residuo, id_modelo_estrutural, id_registro,
        nome_atomo, elemento, cod_alt_pos,
        coordenada_x, coordenada_y, coordenada_z
    )
    VALUES (v_res_a, v_mod_a, 1, 'CA', 'C', NULL, 1.000, 2.000, 3.000)
    RETURNING id INTO v_pos_a;

    -- =========================================================================
    -- 1. TESTES DE RESTRIÇÕES UNIQUE
    -- =========================================================================

    -- Teste 1: uq_metodo_experimental_nome
    BEGIN
        INSERT INTO metodo_experimental (nome) VALUES ('__TEST_METODO_USADO__');
        RAISE EXCEPTION 'FALHA [Teste 1]: permitiu nome de método duplicado.';
    EXCEPTION WHEN unique_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 1: uq_metodo_experimental_nome bloqueou duplicata.';
    END;

    -- Teste 2: uq_entrada_codigo
    BEGIN
        INSERT INTO entrada (codigo, titulo, data_liberacao, resolucao, id_metodo)
        VALUES ('__TEST_A__', 'Duplicata', '2026-01-03', 2.000, v_metodo_usado);
        RAISE EXCEPTION 'FALHA [Teste 2]: permitiu código de entrada duplicado.';
    EXCEPTION WHEN unique_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 2: uq_entrada_codigo bloqueou duplicata.';
    END;

    -- Teste 3: uq_componente_entrada_num
    BEGIN
        INSERT INTO componente_proteico (id_entrada, numero_componente, nome, sequencia)
        VALUES (v_entrada_a, 1, 'Componente A duplicado', 'AAA');
        RAISE EXCEPTION 'FALHA [Teste 3]: permitiu numero_componente duplicado na mesma entrada.';
    EXCEPTION WHEN unique_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 3: uq_componente_entrada_num bloqueou duplicata.';
    END;

    -- Teste 4: uq_cadeia_componente_cod
    BEGIN
        INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia)
        VALUES (v_comp_a, 'A');
        RAISE EXCEPTION 'FALHA [Teste 4]: permitiu cod_cadeia duplicado no mesmo componente.';
    EXCEPTION WHEN unique_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 4: uq_cadeia_componente_cod bloqueou duplicata.';
    END;

    -- Teste 5: uq_residuo_cadeia_pos
    BEGIN
        INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
        VALUES (v_cad_a, 1);
        RAISE EXCEPTION 'FALHA [Teste 5]: permitiu pos_sequencia duplicada na mesma cadeia.';
    EXCEPTION WHEN unique_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 5: uq_residuo_cadeia_pos bloqueou duplicata.';
    END;

    -- Teste 6: uq_modelo_entrada_num (Regra de Negócio 3)
    BEGIN
        INSERT INTO modelo_estrutural (id_entrada, numero_modelo)
        VALUES (v_entrada_a, 1);
        RAISE EXCEPTION 'FALHA [Teste 6]: permitiu numero_modelo duplicado na mesma entrada.';
    EXCEPTION WHEN unique_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 6: uq_modelo_entrada_num bloqueou duplicata (Regra 3).';
    END;

    -- Teste 7: uq_posicao_modelo_registro
    BEGIN
        INSERT INTO posicao_atomica (
            id_residuo, id_modelo_estrutural, id_registro,
            nome_atomo, elemento, coordenada_x, coordenada_y, coordenada_z
        )
        VALUES (v_res_a, v_mod_a, 1, 'N', 'N', 0.000, 0.000, 0.000);
        RAISE EXCEPTION 'FALHA [Teste 7]: permitiu id_registro duplicado no mesmo modelo.';
    EXCEPTION WHEN unique_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 7: uq_posicao_modelo_registro bloqueou duplicata.';
    END;

    -- =========================================================================
    -- 2. TESTES DE RESTRIÇÕES CHECK
    -- =========================================================================

    -- Teste 8: ck_entrada_resolucao (resolucao <= 0)
    BEGIN
        INSERT INTO entrada (codigo, titulo, data_liberacao, resolucao, id_metodo)
        VALUES ('__TEST_CK__', 'Resolução inválida', '2026-01-03', 0.000, v_metodo_usado);
        RAISE EXCEPTION 'FALHA [Teste 8]: permitiu resolucao <= 0.';
    EXCEPTION WHEN check_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 8: ck_entrada_resolucao bloqueou valor <= 0.';
    END;

    -- Teste 9: ck_componente_numero (numero_componente <= 0)
    BEGIN
        INSERT INTO componente_proteico (id_entrada, numero_componente, nome, sequencia)
        VALUES (v_entrada_a, 0, 'Número inválido', 'AAA');
        RAISE EXCEPTION 'FALHA [Teste 9]: permitiu numero_componente <= 0.';
    EXCEPTION WHEN check_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 9: ck_componente_numero bloqueou valor <= 0.';
    END;

    -- Teste 10: ck_residuo_pos (pos_sequencia <= 0)
    BEGIN
        INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
        VALUES (v_cad_a, -1);
        RAISE EXCEPTION 'FALHA [Teste 10]: permitiu pos_sequencia <= 0.';
    EXCEPTION WHEN check_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 10: ck_residuo_pos bloqueou valor <= 0.';
    END;

    -- Teste 11: ck_modelo_numero (numero_modelo <= 0)
    BEGIN
        INSERT INTO modelo_estrutural (id_entrada, numero_modelo)
        VALUES (v_entrada_a, 0);
        RAISE EXCEPTION 'FALHA [Teste 11]: permitiu numero_modelo <= 0.';
    EXCEPTION WHEN check_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 11: ck_modelo_numero bloqueou valor <= 0.';
    END;

    -- Teste 12: ck_posicao_registro (id_registro <= 0)
    BEGIN
        INSERT INTO posicao_atomica (
            id_residuo, id_modelo_estrutural, id_registro,
            nome_atomo, elemento, coordenada_x, coordenada_y, coordenada_z
        )
        VALUES (v_res_a, v_mod_a, 0, 'O', 'O', 0.000, 0.000, 0.000);
        RAISE EXCEPTION 'FALHA [Teste 12]: permitiu id_registro <= 0.';
    EXCEPTION WHEN check_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 12: ck_posicao_registro bloqueou valor <= 0.';
    END;

    -- =========================================================================
    -- 3. TESTES DA REGRA DE NEGÓCIO 4 (TRIGGER)
    -- =========================================================================

    -- Teste 13: INSERT ligando resíduo da entrada A a modelo da entrada B
    BEGIN
        INSERT INTO posicao_atomica (
            id_residuo, id_modelo_estrutural, id_registro,
            nome_atomo, elemento, coordenada_x, coordenada_y, coordenada_z
        )
        VALUES (v_res_a, v_mod_b, 99, 'CB', 'C', 1.000, 1.000, 1.000);
        RAISE EXCEPTION 'FALHA [Teste 13]: trigger permitiu INSERT entre entradas distintas.';
    EXCEPTION WHEN check_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 13: trigger bloqueou INSERT cruzado entre entradas (Regra 4).';
    END;

    -- Teste 14: UPDATE alterando modelo para outra entrada
    BEGIN
        UPDATE posicao_atomica
           SET id_modelo_estrutural = v_mod_b
         WHERE id = v_pos_a;
        RAISE EXCEPTION 'FALHA [Teste 14]: trigger permitiu UPDATE para modelo de outra entrada.';
    EXCEPTION WHEN check_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 14: trigger bloqueou UPDATE cruzado entre entradas (Regra 4).';
    END;

    -- =========================================================================
    -- 4. TESTES DE INTEGRIDADE REFERENCIAL (RESTRICT / CASCADE)
    -- =========================================================================

    -- Teste 15: ON DELETE RESTRICT em metodo_experimental usado por entrada
    BEGIN
        DELETE FROM metodo_experimental WHERE id = v_metodo_usado;
        RAISE EXCEPTION 'FALHA [Teste 15]: permitiu excluir método em uso (ON DELETE RESTRICT).';
    EXCEPTION WHEN foreign_key_violation THEN
        v_passed := v_passed + 1;
        RAISE NOTICE '[OK] Teste 15: ON DELETE RESTRICT impediu exclusão de método em uso.';
    END;

    -- Teste 16: Exclusão permitida para método sem entradas associadas (0,N)
    DELETE FROM metodo_experimental WHERE id = v_metodo_livre;
    SELECT COUNT(*) INTO v_count FROM metodo_experimental WHERE id = v_metodo_livre;
    IF v_count <> 0 THEN
        RAISE EXCEPTION 'FALHA [Teste 16]: não removeu método sem entradas.';
    END IF;
    v_passed := v_passed + 1;
    RAISE NOTICE '[OK] Teste 16: exclusão de método sem entradas concluída.';

    -- Teste 17: ON DELETE CASCADE a partir de entrada
    DELETE FROM entrada WHERE id = v_entrada_a;

    SELECT
        (SELECT COUNT(*) FROM componente_proteico   WHERE id = v_comp_a) +
        (SELECT COUNT(*) FROM cadeia_proteica       WHERE id = v_cad_a)  +
        (SELECT COUNT(*) FROM residuo_de_aminoacido WHERE id = v_res_a)  +
        (SELECT COUNT(*) FROM modelo_estrutural     WHERE id = v_mod_a)  +
        (SELECT COUNT(*) FROM posicao_atomica       WHERE id = v_pos_a)
      INTO v_count;

    IF v_count <> 0 THEN
        RAISE EXCEPTION 'FALHA [Teste 17]: ON DELETE CASCADE deixou % registro(s) órfão(s).', v_count;
    END IF;
    v_passed := v_passed + 1;
    RAISE NOTICE '[OK] Teste 17: ON DELETE CASCADE removeu toda a hierarquia da entrada A.';

    RAISE NOTICE '=================================================================';
    RAISE NOTICE 'RESULTADO: % / 17 testes passaram com sucesso!', v_passed;
    RAISE NOTICE '=================================================================';
END $$;

ROLLBACK;
