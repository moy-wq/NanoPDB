-- =============================================================================
-- Nano PDB - Modelo Físico em PostgreSQL (13+)
-- 05_queries.sql: Consultas de demonstração e validação do modelo
-- =============================================================================
-- Execução (via Docker):
--   docker compose exec -T db psql -U nanopdb_user -d nanopdb < sql/05_queries.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Catálogo de entradas PDB com método experimental (melhor resolução primeiro)
-- -----------------------------------------------------------------------------
SELECT
    e.codigo,
    m.nome          AS metodo_experimental,
    e.resolucao,
    e.data_liberacao,
    e.titulo
FROM entrada e
JOIN metodo_experimental m
  ON m.id = e.id_metodo
ORDER BY e.resolucao ASC NULLS LAST, e.codigo;

-- -----------------------------------------------------------------------------
-- 2. Quantidade de entradas por método experimental (inclui métodos sem uso)
--    Demonstra a cardinalidade (0,N) de metodo_experimental -> entrada
-- -----------------------------------------------------------------------------
SELECT
    m.nome        AS metodo_experimental,
    COUNT(e.id)   AS total_entradas
FROM metodo_experimental m
LEFT JOIN entrada e
  ON e.id_metodo = m.id
GROUP BY m.id, m.nome
ORDER BY total_entradas DESC, m.nome;

-- -----------------------------------------------------------------------------
-- 3. Componentes proteicos, cadeias e quantidade de resíduos observados
--    Inclui cadeias sem resíduos cadastrados (cardinalidade 0,N)
-- -----------------------------------------------------------------------------
SELECT
    e.codigo,
    cp.numero_componente,
    cp.nome                    AS componente,
    c.cod_cadeia,
    c.cod_cadeia_autor,
    LENGTH(cp.sequencia)       AS tamanho_sequencia,
    COUNT(r.id)                AS residuos_observados
FROM entrada e
JOIN componente_proteico cp
  ON cp.id_entrada = e.id
JOIN cadeia_proteica c
  ON c.id_componente_proteico = cp.id
LEFT JOIN residuo_de_aminoacido r
  ON r.id_cadeia = c.id
GROUP BY e.codigo, cp.numero_componente, cp.nome, cp.sequencia, c.cod_cadeia, c.cod_cadeia_autor
ORDER BY e.codigo, cp.numero_componente, c.cod_cadeia;

-- -----------------------------------------------------------------------------
-- 4. Reconstrução completa das coordenadas atômicas da entrada '1CRN'
--    Exibe também conformações alternativas (cod_alt_pos)
-- -----------------------------------------------------------------------------
SELECT
    e.codigo,
    me.numero_modelo,
    c.cod_cadeia,
    r.pos_sequencia,
    pa.id_registro,
    pa.nome_atomo,
    pa.elemento,
    pa.cod_alt_pos,
    pa.coordenada_x,
    pa.coordenada_y,
    pa.coordenada_z
FROM entrada e
JOIN modelo_estrutural me
  ON me.id_entrada = e.id
JOIN posicao_atomica pa
  ON pa.id_modelo_estrutural = me.id
JOIN residuo_de_aminoacido r
  ON r.id = pa.id_residuo
JOIN cadeia_proteica c
  ON c.id = r.id_cadeia
WHERE e.codigo = '1CRN'
ORDER BY me.numero_modelo, pa.id_registro;

-- -----------------------------------------------------------------------------
-- 5. Carbonos alfa (CA) de todas as entradas
--    Explora o índice composto idx_posicao_elemento_atomo (elemento, nome_atomo)
-- -----------------------------------------------------------------------------
SELECT
    e.codigo,
    me.numero_modelo,
    c.cod_cadeia,
    r.pos_sequencia,
    pa.coordenada_x,
    pa.coordenada_y,
    pa.coordenada_z
FROM posicao_atomica pa
JOIN residuo_de_aminoacido r
  ON r.id = pa.id_residuo
JOIN cadeia_proteica c
  ON c.id = r.id_cadeia
JOIN modelo_estrutural me
  ON me.id = pa.id_modelo_estrutural
JOIN entrada e
  ON e.id = me.id_entrada
WHERE pa.elemento = 'C'
  AND pa.nome_atomo = 'CA'
ORDER BY e.codigo, me.numero_modelo, c.cod_cadeia, r.pos_sequencia;

-- -----------------------------------------------------------------------------
-- 6. Comparação de coordenadas entre Modelo 1 e Modelo 2 da entrada RMN '1D3Z'
--    Calcula o deslocamento euclidiano (em Ångströms) de cada átomo
-- -----------------------------------------------------------------------------
SELECT
    e.codigo,
    c.cod_cadeia,
    r.pos_sequencia,
    p1.nome_atomo,
    ROUND(
        SQRT(
            POWER(p2.coordenada_x - p1.coordenada_x, 2) +
            POWER(p2.coordenada_y - p1.coordenada_y, 2) +
            POWER(p2.coordenada_z - p1.coordenada_z, 2)
        )::NUMERIC,
        3
    ) AS deslocamento_angstroms
FROM entrada e
JOIN modelo_estrutural m1
  ON m1.id_entrada = e.id AND m1.numero_modelo = 1
JOIN modelo_estrutural m2
  ON m2.id_entrada = e.id AND m2.numero_modelo = 2
JOIN posicao_atomica p1
  ON p1.id_modelo_estrutural = m1.id
JOIN posicao_atomica p2
  ON p2.id_modelo_estrutural = m2.id
 AND p2.id_residuo = p1.id_residuo
 AND p2.nome_atomo = p1.nome_atomo
 AND p2.cod_alt_pos IS NOT DISTINCT FROM p1.cod_alt_pos
JOIN residuo_de_aminoacido r
  ON r.id = p1.id_residuo
JOIN cadeia_proteica c
  ON c.id = r.id_cadeia
WHERE e.codigo = '1D3Z'
ORDER BY c.cod_cadeia, r.pos_sequencia, p1.id_registro;

-- -----------------------------------------------------------------------------
-- 7. Resumo quantitativo por entrada PDB
-- -----------------------------------------------------------------------------
SELECT
    e.codigo,
    COUNT(DISTINCT cp.id) AS total_componentes,
    COUNT(DISTINCT c.id)  AS total_cadeias,
    COUNT(DISTINCT r.id)  AS total_residuos,
    COUNT(DISTINCT me.id) AS total_modelos,
    COUNT(DISTINCT pa.id) AS total_posicoes_atomicas
FROM entrada e
LEFT JOIN componente_proteico cp
  ON cp.id_entrada = e.id
LEFT JOIN cadeia_proteica c
  ON c.id_componente_proteico = cp.id
LEFT JOIN residuo_de_aminoacido r
  ON r.id_cadeia = c.id
LEFT JOIN modelo_estrutural me
  ON me.id_entrada = e.id
LEFT JOIN posicao_atomica pa
  ON pa.id_modelo_estrutural = me.id
GROUP BY e.id, e.codigo
ORDER BY e.codigo;
