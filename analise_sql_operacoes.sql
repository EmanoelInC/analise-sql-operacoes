-- ============================================================
-- Projeto: analise-sql-operacoes
-- Autor: Emanoel Cavalcante
-- Contexto: Análise de dados operacionais via SQL
--           baseada em cenários reais de logística e
--           varejo farmacêutico
-- ============================================================


-- ────────────────────────────────────────
-- 1. CRIAÇÃO DAS TABELAS
-- ────────────────────────────────────────

CREATE TABLE IF NOT EXISTS clientes (
    id          INTEGER PRIMARY KEY,
    nome        TEXT NOT NULL,
    segmento    TEXT,   -- 'logistica' | 'farmacia'
    regiao      TEXT
);

CREATE TABLE IF NOT EXISTS produtos (
    id          INTEGER PRIMARY KEY,
    sku         TEXT NOT NULL,
    descricao   TEXT,
    categoria   TEXT,
    custo       REAL,
    preco_venda REAL
);

CREATE TABLE IF NOT EXISTS pedidos (
    id              INTEGER PRIMARY KEY,
    cliente_id      INTEGER REFERENCES clientes(id),
    data_pedido     DATE,
    data_entrega    DATE,
    sla_prometido   INTEGER,  -- dias
    status          TEXT      -- 'entregue' | 'devolvido' | 'atrasado'
);

CREATE TABLE IF NOT EXISTS itens_pedido (
    id          INTEGER PRIMARY KEY,
    pedido_id   INTEGER REFERENCES pedidos(id),
    produto_id  INTEGER REFERENCES produtos(id),
    quantidade  INTEGER,
    preco_unit  REAL
);

CREATE TABLE IF NOT EXISTS devolucoes (
    id          INTEGER PRIMARY KEY,
    pedido_id   INTEGER REFERENCES pedidos(id),
    motivo      TEXT,
    data_dev    DATE,
    tons        REAL
);


-- ────────────────────────────────────────
-- 2. CONSULTAS ANALÍTICAS
-- ────────────────────────────────────────

-- ► 2.1 Taxa de cumprimento de SLA por cliente
--   Mostra quais clientes têm mais atrasos na entrega
SELECT
    c.nome                                              AS cliente,
    c.segmento,
    COUNT(p.id)                                         AS total_pedidos,
    SUM(CASE WHEN p.status = 'entregue'
             AND julianday(p.data_entrega) - julianday(p.data_pedido) <= p.sla_prometido
             THEN 1 ELSE 0 END)                         AS pedidos_no_prazo,
    ROUND(
        100.0 * SUM(CASE WHEN p.status = 'entregue'
                         AND julianday(p.data_entrega) - julianday(p.data_pedido) <= p.sla_prometido
                         THEN 1 ELSE 0 END) / COUNT(p.id), 2
    )                                                   AS sla_pct,
    CASE
        WHEN ROUND(100.0 * SUM(CASE WHEN p.status = 'entregue'
                                    AND julianday(p.data_entrega) - julianday(p.data_pedido) <= p.sla_prometido
                                    THEN 1 ELSE 0 END) / COUNT(p.id), 2) >= 95 THEN '✓ Meta atingida'
        ELSE '✗ Abaixo da meta'
    END                                                 AS status_sla
FROM pedidos p
JOIN clientes c ON c.id = p.cliente_id
GROUP BY c.id, c.nome, c.segmento
ORDER BY sla_pct DESC;


-- ► 2.2 Curva ABC de produtos por faturamento
--   Classifica SKUs em A (70%), B (20%), C (10%)
WITH faturamento AS (
    SELECT
        pr.sku,
        pr.descricao,
        pr.categoria,
        SUM(ip.quantidade * ip.preco_unit)              AS faturamento_total
    FROM itens_pedido ip
    JOIN produtos pr ON pr.id = ip.produto_id
    GROUP BY pr.id, pr.sku, pr.descricao, pr.categoria
),
ranking AS (
    SELECT *,
        SUM(faturamento_total) OVER ()                  AS total_geral,
        SUM(faturamento_total) OVER (
            ORDER BY faturamento_total DESC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        )                                               AS acumulado
    FROM faturamento
)
SELECT
    sku,
    descricao,
    categoria,
    ROUND(faturamento_total, 2)                         AS faturamento,
    ROUND(100.0 * faturamento_total / total_geral, 2)   AS pct_total,
    ROUND(100.0 * acumulado / total_geral, 2)           AS pct_acumulado,
    CASE
        WHEN 100.0 * acumulado / total_geral <= 70 THEN 'A'
        WHEN 100.0 * acumulado / total_geral <= 90 THEN 'B'
        WHEN 100.0 * acumulado / total_geral <= 99 THEN 'C'
        ELSE 'D'
    END                                                 AS curva
FROM ranking
ORDER BY faturamento_total DESC;


-- ► 2.3 Análise de devoluções por motivo e período (MoM)
SELECT
    strftime('%Y-%m', d.data_dev)                       AS mes,
    d.motivo,
    COUNT(*)                                            AS qtd_devolucoes,
    ROUND(SUM(d.tons), 2)                               AS tons_devolvidas,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (
        PARTITION BY strftime('%Y-%m', d.data_dev)
    ), 2)                                               AS pct_mes
FROM devolucoes d
GROUP BY mes, d.motivo
ORDER BY mes DESC, qtd_devolucoes DESC;


-- ► 2.4 CMV e margem bruta por categoria
SELECT
    pr.categoria,
    COUNT(DISTINCT pr.id)                               AS qtd_produtos,
    ROUND(SUM(ip.quantidade * pr.custo), 2)             AS cmv_total,
    ROUND(SUM(ip.quantidade * ip.preco_unit), 2)        AS receita_total,
    ROUND(SUM(ip.quantidade * ip.preco_unit)
        - SUM(ip.quantidade * pr.custo), 2)             AS margem_bruta,
    ROUND(100.0 * (SUM(ip.quantidade * ip.preco_unit)
        - SUM(ip.quantidade * pr.custo))
        / NULLIF(SUM(ip.quantidade * ip.preco_unit), 0), 2) AS margem_pct
FROM itens_pedido ip
JOIN produtos pr ON pr.id = ip.produto_id
GROUP BY pr.categoria
ORDER BY margem_pct DESC;


-- ► 2.5 Ranking de transportadoras por taxa de devolução
--   Identifica transportadoras com maior índice de problema
WITH total_por_transportadora AS (
    SELECT
        c.nome                                          AS transportadora,
        COUNT(DISTINCT p.id)                            AS total_entregas
    FROM pedidos p
    JOIN clientes c ON c.id = p.cliente_id
    WHERE c.segmento = 'logistica'
    GROUP BY c.nome
),
dev_por_transportadora AS (
    SELECT
        c.nome                                          AS transportadora,
        COUNT(d.id)                                     AS total_devolucoes,
        ROUND(SUM(d.tons), 2)                           AS tons_devolvidas
    FROM devolucoes d
    JOIN pedidos p  ON p.id  = d.pedido_id
    JOIN clientes c ON c.id  = p.cliente_id
    WHERE c.segmento = 'logistica'
    GROUP BY c.nome
)
SELECT
    t.transportadora,
    t.total_entregas,
    COALESCE(d.total_devolucoes, 0)                     AS total_devolucoes,
    COALESCE(d.tons_devolvidas, 0)                      AS tons_devolvidas,
    ROUND(100.0 * COALESCE(d.total_devolucoes, 0)
        / NULLIF(t.total_entregas, 0), 2)               AS taxa_devolucao_pct,
    CASE
        WHEN ROUND(100.0 * COALESCE(d.total_devolucoes,0)
            / NULLIF(t.total_entregas,0),2) <= 5  THEN '✓ Dentro do SLA'
        WHEN ROUND(100.0 * COALESCE(d.total_devolucoes,0)
            / NULLIF(t.total_entregas,0),2) <= 10 THEN '⚠ Atenção'
        ELSE '✗ Acima do SLA'
    END                                                 AS status
FROM total_por_transportadora t
LEFT JOIN dev_por_transportadora d USING (transportadora)
ORDER BY taxa_devolucao_pct DESC;


-- ► 2.6 Variação MoM de faturamento (Month over Month)
WITH mensal AS (
    SELECT
        strftime('%Y-%m', p.data_pedido)                AS mes,
        ROUND(SUM(ip.quantidade * ip.preco_unit), 2)    AS receita
    FROM pedidos p
    JOIN itens_pedido ip ON ip.pedido_id = p.id
    WHERE p.status = 'entregue'
    GROUP BY mes
)
SELECT
    mes,
    receita,
    LAG(receita) OVER (ORDER BY mes)                    AS receita_mes_anterior,
    ROUND(100.0 * (receita - LAG(receita) OVER (ORDER BY mes))
        / NULLIF(LAG(receita) OVER (ORDER BY mes), 0), 2) AS variacao_mom_pct
FROM mensal
ORDER BY mes;
