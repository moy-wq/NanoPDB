
DO $$
DECLARE
    -- Métodos experimentais
    v_metodo_raios_x UUID;
    v_metodo_rmn     UUID;

    -- Entradas PDB
    v_entrada_1crn   UUID;
    v_entrada_4hhb   UUID;
    v_entrada_1d3z   UUID;

    -- Componentes proteicos
    v_comp_1crn_1    UUID;
    v_comp_4hhb_a    UUID;
    v_comp_4hhb_b    UUID;
    v_comp_1d3z_1    UUID;

    -- Cadeias proteicas
    v_cad_1crn_a     UUID;
    v_cad_4hhb_a     UUID;
    v_cad_4hhb_c     UUID;
    v_cad_4hhb_b     UUID;
    v_cad_1d3z_a     UUID;

    -- Resíduos de aminoácidos
    v_res_1crn_1     UUID;
    v_res_1crn_2     UUID;
    v_res_4hhb_a1    UUID;
    v_res_4hhb_c1    UUID;
    v_res_4hhb_b1    UUID;
    v_res_1d3z_1     UUID;
    v_res_1d3z_2     UUID;

    -- Modelos estruturais
    v_mod_1crn_1     UUID;
    v_mod_4hhb_1     UUID;
    v_mod_1d3z_1     UUID;
    v_mod_1d3z_2     UUID;
BEGIN

    INSERT INTO metodo_experimental (nome)
    VALUES ('Difração de Raios X')
    RETURNING id INTO v_metodo_raios_x;

    INSERT INTO metodo_experimental (nome)
    VALUES ('Ressonância Magnética Nuclear em Solução')
    RETURNING id INTO v_metodo_rmn;

    -- Método cadastrado sem entradas associadas (cardinalidade 0,N)
    INSERT INTO metodo_experimental (nome)
    VALUES ('Microscopia Crioeletrônica');

    -- 2. Entrada 1CRN (Crambina - Raios X, 1 componente, 1 cadeia, pos. alt.)
    INSERT INTO entrada (codigo, titulo, data_liberacao, resolucao, id_metodo)
    VALUES (
        '1CRN',
        'Water structure of a hydrophobic protein at atomic resolution: pentagon rings of water molecules in crystals of crambin',
        '1981-04-30',
        0.945,
        v_metodo_raios_x
    )
    RETURNING id INTO v_entrada_1crn;

    INSERT INTO componente_proteico (id_entrada, numero_componente, nome, sequencia)
    VALUES (
        v_entrada_1crn,
        1,
        'Crambin',
        'TTCCPSIVARSNFNVCRLPGTPEAICATYTGCIIIPGATCPGDYAN'
    )
    RETURNING id INTO v_comp_1crn_1;

    INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia, cod_cadeia_autor)
    VALUES (v_comp_1crn_1, 'A', 'A')
    RETURNING id INTO v_cad_1crn_a;

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_1crn_a, 1)
    RETURNING id INTO v_res_1crn_1;

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_1crn_a, 2)
    RETURNING id INTO v_res_1crn_2;

    INSERT INTO modelo_estrutural (id_entrada, numero_modelo)
    VALUES (v_entrada_1crn, 1)
    RETURNING id INTO v_mod_1crn_1;

    INSERT INTO posicao_atomica (
        id_residuo, id_modelo_estrutural, id_registro,
        nome_atomo, elemento, cod_alt_pos,
        coordenada_x, coordenada_y, coordenada_z
    )
    VALUES
        (v_res_1crn_1, v_mod_1crn_1, 1, 'N',   'N', NULL, 17.047, 14.099,  3.625),
        (v_res_1crn_1, v_mod_1crn_1, 2, 'CA',  'C', NULL, 16.967, 12.784,  4.338),
        (v_res_1crn_1, v_mod_1crn_1, 3, 'C',   'C', NULL, 15.685, 12.755,  5.133),
        (v_res_1crn_1, v_mod_1crn_1, 4, 'O',   'O', NULL, 15.268, 13.825,  5.594),
        -- Exemplo de conformação alternativa (cod_alt_pos = 'A' e 'B')
        (v_res_1crn_2, v_mod_1crn_1, 5, 'OG1', 'O', 'A',  14.120, 11.430,  6.210),
        (v_res_1crn_2, v_mod_1crn_1, 6, 'OG1', 'O', 'B',  14.380, 11.190,  6.490);

    -- 3. Entrada 4HHB (Hemoglobina - Complexo proteico: 2 componentes, 4 cadeias)
    INSERT INTO entrada (codigo, titulo, data_liberacao, resolucao, id_metodo)
    VALUES (
        '4HHB',
        'The crystal structure of human deoxyhaemoglobin at 1.74 A resolution',
        '1984-07-17',
        1.740,
        v_metodo_raios_x
    )
    RETURNING id INTO v_entrada_4hhb;

    INSERT INTO componente_proteico (id_entrada, numero_componente, nome, sequencia)
    VALUES (
        v_entrada_4hhb,
        1,
        'Hemoglobin subunit alpha',
        'VLSPADKTNVKAAWGKVGAHAGEYGAEALERMFLSFPTTKTYFPHFDLSHGSAQVKGHGKKVADALTNAVAHVDDMPNALSALSDLHAHKLRVDPVNFKLLSHCLLVTLAAHLPAEFTPAVHASLDKFLASVSTVLTSKYR'
    )
    RETURNING id INTO v_comp_4hhb_a;

    INSERT INTO componente_proteico (id_entrada, numero_componente, nome, sequencia)
    VALUES (
        v_entrada_4hhb,
        2,
        'Hemoglobin subunit beta',
        'VHLTPEEKSAVTALWGKVNVDEVGGEALGRLLVVYPWTQRFFESFGDLSTPDAVMGNPKVKAHGKKVLGAFSDGLAHLDNLKGTFATLSELHCDKLHVDPENFRLLGNVLVCVLAHHFGKEFTPPVQAAYQKVVAGVANALAHKYH'
    )
    RETURNING id INTO v_comp_4hhb_b;

    -- Componente 1 (subunidade alfa) aparece em duas cadeias: A e C
    INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia, cod_cadeia_autor)
    VALUES (v_comp_4hhb_a, 'A', 'A')
    RETURNING id INTO v_cad_4hhb_a;

    INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia, cod_cadeia_autor)
    VALUES (v_comp_4hhb_a, 'C', 'C')
    RETURNING id INTO v_cad_4hhb_c;

    -- Componente 2 (subunidade beta) aparece em duas cadeias: B e D
    INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia, cod_cadeia_autor)
    VALUES (v_comp_4hhb_b, 'B', 'B')
    RETURNING id INTO v_cad_4hhb_b;

    -- Cadeia D cadastrada sem resíduos observados (cardinalidade 0,N)
    INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia, cod_cadeia_autor)
    VALUES (v_comp_4hhb_b, 'D', 'D');

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_4hhb_a, 1)
    RETURNING id INTO v_res_4hhb_a1;

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_4hhb_c, 1)
    RETURNING id INTO v_res_4hhb_c1;

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_4hhb_b, 1)
    RETURNING id INTO v_res_4hhb_b1;

    INSERT INTO modelo_estrutural (id_entrada, numero_modelo)
    VALUES (v_entrada_4hhb, 1)
    RETURNING id INTO v_mod_4hhb_1;

    INSERT INTO posicao_atomica (
        id_residuo, id_modelo_estrutural, id_registro,
        nome_atomo, elemento, cod_alt_pos,
        coordenada_x, coordenada_y, coordenada_z
    )
    VALUES
        (v_res_4hhb_a1, v_mod_4hhb_1, 1, 'N',  'N', NULL,  6.204, 16.869,  4.854),
        (v_res_4hhb_a1, v_mod_4hhb_1, 2, 'CA', 'C', NULL,  6.913, 17.759,  4.607),
        (v_res_4hhb_c1, v_mod_4hhb_1, 3, 'N',  'N', NULL, -6.110, 16.512, -4.920),
        (v_res_4hhb_c1, v_mod_4hhb_1, 4, 'CA', 'C', NULL, -6.845, 17.420, -4.510),
        (v_res_4hhb_b1, v_mod_4hhb_1, 5, 'N',  'N', NULL,  9.143, -20.582,  1.231),
        (v_res_4hhb_b1, v_mod_4hhb_1, 6, 'CA', 'C', NULL,  8.824, -19.164,  1.099);

    -- 4. Entrada 1D3Z (Ubiquitina - RMN em solução, resolucao NULL, 2 modelos)
    INSERT INTO entrada (codigo, titulo, data_liberacao, resolucao, id_metodo)
    VALUES (
        '1D3Z',
        'Solution structure of human ubiquitin',
        '1999-10-12',
        NULL,
        v_metodo_rmn
    )
    RETURNING id INTO v_entrada_1d3z;

    INSERT INTO componente_proteico (id_entrada, numero_componente, nome, sequencia)
    VALUES (
        v_entrada_1d3z,
        1,
        'Ubiquitin',
        'MQIFVKTLTGKTITLEVEPSDTIENVKAKIQDKEGIPPDQQRLIFAGKQLEDGRTLSDYNIQKESTLHLVLRLRGG'
    )
    RETURNING id INTO v_comp_1d3z_1;

    INSERT INTO cadeia_proteica (id_componente_proteico, cod_cadeia, cod_cadeia_autor)
    VALUES (v_comp_1d3z_1, 'A', 'A')
    RETURNING id INTO v_cad_1d3z_a;

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_1d3z_a, 1)
    RETURNING id INTO v_res_1d3z_1;

    INSERT INTO residuo_de_aminoacido (id_cadeia, pos_sequencia)
    VALUES (v_cad_1d3z_a, 2)
    RETURNING id INTO v_res_1d3z_2;

    -- Dois modelos estruturais para a mesma entrada (típico de RMN)
    INSERT INTO modelo_estrutural (id_entrada, numero_modelo)
    VALUES (v_entrada_1d3z, 1)
    RETURNING id INTO v_mod_1d3z_1;

    INSERT INTO modelo_estrutural (id_entrada, numero_modelo)
    VALUES (v_entrada_1d3z, 2)
    RETURNING id INTO v_mod_1d3z_2;

    INSERT INTO posicao_atomica (
        id_residuo, id_modelo_estrutural, id_registro,
        nome_atomo, elemento, cod_alt_pos,
        coordenada_x, coordenada_y, coordenada_z
    )
    VALUES
        -- Modelo 1
        (v_res_1d3z_1, v_mod_1d3z_1, 1, 'N',  'N', NULL,  2.145, -4.312,  8.761),
        (v_res_1d3z_1, v_mod_1d3z_1, 2, 'CA', 'C', NULL,  3.210, -3.504,  8.112),
        (v_res_1d3z_2, v_mod_1d3z_1, 3, 'CA', 'C', NULL,  5.890, -1.920,  6.445),
        -- Modelo 2 (mesmos resíduos com coordenadas distintas)
        (v_res_1d3z_1, v_mod_1d3z_2, 1, 'N',  'N', NULL,  2.310, -4.198,  8.902),
        (v_res_1d3z_1, v_mod_1d3z_2, 2, 'CA', 'C', NULL,  3.355, -3.410,  8.240),
        (v_res_1d3z_2, v_mod_1d3z_2, 3, 'CA', 'C', NULL,  6.012, -1.805,  6.590);
END $$;
