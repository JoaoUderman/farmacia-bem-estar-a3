-- =====================================================================
-- Farmácia Bem-Estar | Projeto A3 de Banco de Dados
-- Arquivo 03 de 03: DQL (Data Query Language)
--
-- Consultas de gestão pedidas no levantamento (relatórios do gerente) e
-- no edital (INNER JOIN, LEFT JOIN, GROUP BY, COUNT, AVG, filtros de data).
-- Cada consulta traz: a pergunta de negócio e o que ela demonstra de SQL.
--
-- Pré-requisito: 01_ddl.sql e 02_dml.sql executados.
-- No Workbench, posicione o cursor numa consulta e use Ctrl+Enter para
-- executar só ela. Os períodos usam @inicio e @fim (ajuste à vontade).
-- =====================================================================

USE farmacia_a3;

SET @inicio = CURRENT_DATE - INTERVAL 60 DAY;
SET @fim    = CURRENT_DATE;


-- ---------------------------------------------------------------------
-- Q1. ESTOQUE ATUAL POR PRODUTO (RF12)
-- Pergunta: quanto tenho de cada produto e quanto disso posso vender?
--   fisico ....... tudo o que está na prateleira (inclui vencido/bloqueado)
--   disponivel ... só o que pode ser vendido hoje
-- Demonstra: VIEW, LEFT JOIN, SUM com CASE, GROUP BY
-- ---------------------------------------------------------------------
SELECT p.cod_produto,
       p.nome                                   AS produto,
       c.nome                                   AS categoria,
       COALESCE(SUM(s.saldo), 0)                AS fisico,
       COALESCE(SUM(CASE WHEN p.ativo = 1
                          AND l.bloqueado = 0 AND l.validade >= CURRENT_DATE
                         THEN s.saldo END), 0)  AS disponivel,
       p.estoque_minimo
FROM Produto p
JOIN Categoria  c ON c.id_categoria = p.id_categoria
LEFT JOIN Lote       l ON l.cod_produto = p.cod_produto
LEFT JOIN Saldo_Lote s ON s.id_lote     = l.id_lote
GROUP BY p.cod_produto, p.nome, c.nome, p.estoque_minimo
ORDER BY p.nome;


-- ---------------------------------------------------------------------
-- Q2. ESTOQUE ABAIXO DO MÍNIMO (relatório "estoque baixo")
-- Pergunta: o que preciso recomprar?
-- Demonstra: subconsulta na cláusula FROM + HAVING
-- ---------------------------------------------------------------------
SELECT p.nome AS produto,
       p.estoque_minimo,
       COALESCE(SUM(CASE WHEN l.bloqueado = 0 AND l.validade >= CURRENT_DATE
                         THEN s.saldo END), 0) AS disponivel
FROM Produto p
LEFT JOIN Lote       l ON l.cod_produto = p.cod_produto
LEFT JOIN Saldo_Lote s ON s.id_lote     = l.id_lote
WHERE p.ativo = 1
GROUP BY p.cod_produto, p.nome, p.estoque_minimo
HAVING disponivel < p.estoque_minimo
ORDER BY disponivel - p.estoque_minimo;


-- ---------------------------------------------------------------------
-- Q3. LOTES VENCIDOS OU VENCENDO EM ATÉ 30 DIAS, COM SALDO
-- Pergunta: o que preciso tirar da prateleira ou vender logo?
-- Demonstra: filtro temporal com INTERVAL, DATEDIFF, CASE
-- ---------------------------------------------------------------------
SELECT p.nome                              AS produto,
       l.codigo_fabricacao                 AS lote,
       l.validade,
       DATEDIFF(l.validade, CURRENT_DATE)  AS dias_para_vencer,
       s.saldo,
       CASE WHEN l.validade < CURRENT_DATE THEN 'vencido'
            ELSE 'vence em breve' END      AS situacao
FROM Saldo_Lote s
JOIN Lote    l ON l.id_lote     = s.id_lote
JOIN Produto p ON p.cod_produto = l.cod_produto
WHERE s.saldo > 0
  AND l.validade <= CURRENT_DATE + INTERVAL 30 DAY
ORDER BY l.validade;


-- ---------------------------------------------------------------------
-- Q4. VENDAS DO PERÍODO (RF22, RF23)
-- Pergunta: quais vendas aconteceram entre @inicio e @fim?
-- Demonstra: VIEW + LEFT JOIN (venda pode não ter cliente) + BETWEEN
-- ---------------------------------------------------------------------
SELECT r.id_venda,
       r.data_hora,
       COALESCE(c.nome, '(sem cadastro)') AS cliente,
       f.nome                             AS vendedor,
       r.valor_bruto, r.desconto_fixo, r.valor_total,
       r.meio, r.situacao
FROM Venda_Resumo r
JOIN Funcionario f ON f.matricula  = r.matricula_vendedor
LEFT JOIN Cliente c ON c.id_cliente = r.id_cliente
WHERE DATE(r.data_hora) BETWEEN @inicio AND @fim
ORDER BY r.data_hora;


-- ---------------------------------------------------------------------
-- Q5. FATURAMENTO E VOLUME POR CATEGORIA NO PERÍODO
-- (equivalente ao exemplo do edital: "volume de atendimentos por
--  especialidade em determinado intervalo")
-- Demonstra: INNER JOIN de 6 tabelas, COUNT DISTINCT, SUM, GROUP BY,
--            NOT EXISTS (exclui vendas canceladas)
-- ---------------------------------------------------------------------
SELECT c.nome                                   AS categoria,
       COUNT(DISTINCT v.id_venda)               AS qtd_vendas,
       SUM(i.quantidade)                        AS unidades,
       SUM(i.quantidade * i.preco_praticado)    AS faturamento_bruto
FROM Venda v
JOIN Pagamento  pg ON pg.id_venda     = v.id_venda        -- só vendas concluídas
JOIN Item_Venda i  ON i.id_venda      = v.id_venda
JOIN Lote       l  ON l.id_lote       = i.id_lote
JOIN Produto    p  ON p.cod_produto   = l.cod_produto
JOIN Categoria  c  ON c.id_categoria  = p.id_categoria
WHERE DATE(v.data_hora) BETWEEN @inicio AND @fim
  AND NOT EXISTS (SELECT 1 FROM Cancelamento x WHERE x.id_venda = v.id_venda)
GROUP BY c.id_categoria, c.nome
ORDER BY faturamento_bruto DESC;


-- ---------------------------------------------------------------------
-- Q6. TICKET MÉDIO POR VENDEDOR NO PERÍODO
-- Pergunta: quem vende mais e qual o valor médio de cada venda?
-- Demonstra: AVG, COUNT, SUM, MAX sobre a view
-- ---------------------------------------------------------------------
SELECT f.matricula,
       f.nome                        AS vendedor,
       f.cargo,
       COUNT(*)                      AS qtd_vendas,
       SUM(r.valor_total)            AS total_vendido,
       ROUND(AVG(r.valor_total), 2)  AS ticket_medio,
       MAX(r.valor_total)            AS maior_venda
FROM Venda_Resumo r
JOIN Funcionario f ON f.matricula = r.matricula_vendedor
WHERE r.situacao = 'concluída'
  AND DATE(r.data_hora) BETWEEN @inicio AND @fim
GROUP BY f.matricula, f.nome, f.cargo
ORDER BY ticket_medio DESC;


-- ---------------------------------------------------------------------
-- Q7. PRODUTOS MAIS VENDIDOS (TOP 5)
-- Demonstra: GROUP BY, SUM, ORDER BY, LIMIT
-- ---------------------------------------------------------------------
SELECT p.nome                                AS produto,
       SUM(i.quantidade)                     AS unidades,
       SUM(i.quantidade * i.preco_praticado) AS faturamento
FROM Item_Venda i
JOIN Pagamento pg ON pg.id_venda   = i.id_venda
JOIN Lote      l  ON l.id_lote     = i.id_lote
JOIN Produto   p  ON p.cod_produto = l.cod_produto
WHERE NOT EXISTS (SELECT 1 FROM Cancelamento x WHERE x.id_venda = i.id_venda)
GROUP BY p.cod_produto, p.nome
ORDER BY unidades DESC, faturamento DESC
LIMIT 5;


-- ---------------------------------------------------------------------
-- Q8. VENDAS CANCELADAS
-- Pergunta: o que foi cancelado, por quem, e por quê?
-- Demonstra: JOIN com dois papéis do mesmo funcionário (vendedor e
--            responsável pelo cancelamento) usando aliases diferentes
-- ---------------------------------------------------------------------
SELECT r.id_venda,
       r.data_hora           AS vendida_em,
       x.cancelado_em,
       vend.nome             AS vendedor,
       resp.nome             AS cancelado_por,
       r.valor_total,
       x.justificativa
FROM Cancelamento x
JOIN Venda_Resumo r    ON r.id_venda     = x.id_venda
JOIN Funcionario  vend ON vend.matricula = r.matricula_vendedor
JOIN Funcionario  resp ON resp.matricula = x.matricula_responsavel
ORDER BY x.cancelado_em DESC;


-- ---------------------------------------------------------------------
-- Q9. HISTÓRICO DE COMPRAS POR FORNECEDOR
-- Pergunta: quanto comprei de cada fornecedor e a que custo médio?
-- Demonstra: LEFT JOIN (fornecedor sem compra aparece com zero),
--            média ponderada, AVG
-- ---------------------------------------------------------------------
SELECT f.razao_social,
       COUNT(DISTINCT c.id_compra)                                  AS compras,
       COALESCE(SUM(i.qtd_comprada), 0)                             AS unidades,
       COALESCE(SUM(i.qtd_comprada * i.custo_unitario), 0)          AS valor_total,
       ROUND(AVG(i.custo_unitario), 2)                              AS custo_medio_simples,
       ROUND(SUM(i.qtd_comprada * i.custo_unitario) / SUM(i.qtd_comprada), 2) AS custo_medio_ponderado
FROM Fornecedor f
LEFT JOIN Compra      c ON c.id_fornecedor = f.id_fornecedor
LEFT JOIN Item_Compra i ON i.id_compra     = c.id_compra
GROUP BY f.id_fornecedor, f.razao_social
ORDER BY valor_total DESC;


-- ---------------------------------------------------------------------
-- Q10. CUSTO DE UM MESMO PRODUTO EM COMPRAS DIFERENTES (cenário CT07)
-- Demonstra: o custo histórico preservado em Item_Compra
-- ---------------------------------------------------------------------
SELECT p.nome AS produto, c.id_compra, c.data_compra, f.razao_social,
       i.qtd_comprada, i.custo_unitario,
       IF(r.id_compra IS NULL, 'pendente', 'recebida') AS recebimento
FROM Item_Compra i
JOIN Compra     c ON c.id_compra     = i.id_compra
JOIN Fornecedor f ON f.id_fornecedor = c.id_fornecedor
JOIN Produto    p ON p.cod_produto   = i.cod_produto
LEFT JOIN Recebimento r ON r.id_compra = c.id_compra
WHERE p.cod_produto = 3                -- Ibuprofeno 400 mg
ORDER BY c.data_compra;


-- ---------------------------------------------------------------------
-- Q11. CLIENTES ATIVOS SEM NENHUMA VENDA CONCLUÍDA
-- Venda em aberto ou cancelada não conta como compra.
-- Demonstra: NOT EXISTS (subconsulta correlacionada) sobre uma view
-- ---------------------------------------------------------------------
SELECT c.id_cliente, c.nome, c.telefone, c.email
FROM Cliente c
WHERE c.ativo = 1
  AND NOT EXISTS (SELECT 1 FROM Venda_Resumo r
                  WHERE r.id_cliente = c.id_cliente
                    AND r.situacao = 'concluída')
ORDER BY c.nome;


-- ---------------------------------------------------------------------
-- Q12. HISTÓRICO DE COMPRAS DE UM CLIENTE
-- Demonstra: JOIN em cadeia venda -> item -> lote -> produto
-- ---------------------------------------------------------------------
SELECT r.id_venda, r.data_hora, r.situacao,
       p.nome AS produto, i.quantidade, i.preco_praticado
FROM Venda_Resumo r
JOIN Item_Venda i ON i.id_venda    = r.id_venda
JOIN Lote       l ON l.id_lote     = i.id_lote
JOIN Produto    p ON p.cod_produto = l.cod_produto
WHERE r.id_cliente = 1                 -- Mariana Souza Lima
ORDER BY r.data_hora DESC, i.linha;


-- ---------------------------------------------------------------------
-- Q13. HISTÓRICO DE MOVIMENTAÇÕES DE UM LOTE (RF14)
-- Pergunta: o que aconteceu com o lote PAR2601A desde que chegou?
-- Demonstra: VIEW com UNION ALL + soma acumulada (função de janela)
-- ---------------------------------------------------------------------
SELECT m.data_hora, m.natureza, m.variacao,
       SUM(m.variacao) OVER (ORDER BY m.data_hora, m.natureza) AS saldo_apos,
       f.nome AS responsavel, m.origem, m.motivo
FROM Movimentacao_Estoque m
JOIN Lote        l ON l.id_lote   = m.id_lote
JOIN Funcionario f ON f.matricula = m.matricula
WHERE l.codigo_fabricacao = 'PAR2601A'
ORDER BY m.data_hora, m.natureza;


-- ---------------------------------------------------------------------
-- Q14. RASTREABILIDADE DE LOTE (RF24)
-- Pergunta: de quais compras veio o lote PAR2604B e em quais vendas saiu?
-- Demonstra: UNION de duas consultas com JOINs diferentes
-- ---------------------------------------------------------------------
SELECT 'entrada' AS tipo, c.id_compra AS operacao, c.data_compra AS data,
       f.razao_social AS parceiro, d.qtd_recebida AS quantidade
FROM Distribuicao d
JOIN Lote       l ON l.id_lote       = d.id_lote
JOIN Compra     c ON c.id_compra     = d.id_compra
JOIN Fornecedor f ON f.id_fornecedor = c.id_fornecedor
WHERE l.codigo_fabricacao = 'PAR2604B'
UNION ALL
SELECT 'saída', v.id_venda, DATE(v.data_hora),
       COALESCE(cl.nome, '(sem cadastro)'), i.quantidade
FROM Item_Venda i
JOIN Lote  l ON l.id_lote  = i.id_lote
JOIN Venda v ON v.id_venda = i.id_venda
LEFT JOIN Cliente cl ON cl.id_cliente = v.id_cliente
WHERE l.codigo_fabricacao = 'PAR2604B'
ORDER BY data;


-- ---------------------------------------------------------------------
-- Q15. PREÇO HISTÓRICO x PREÇO ATUAL (cenário CT05)
-- Pergunta: o reajuste do Paracetamol alterou as vendas antigas?
-- ---------------------------------------------------------------------
SELECT p.nome, p.preco_atual, i.id_venda, i.preco_praticado
FROM Item_Venda i
JOIN Lote    l ON l.id_lote     = i.id_lote
JOIN Produto p ON p.cod_produto = l.cod_produto
WHERE p.cod_produto = 1
ORDER BY i.id_venda;


-- ---------------------------------------------------------------------
-- Q16. VENDAS DE PRODUTOS COM RECEITA (RN13)
-- Pergunta: quem prescreveu, para quem e qual farmacêutico vendeu?
-- Demonstra: JOIN entre seis tabelas, LEFT JOIN, IF, CONCAT
-- ---------------------------------------------------------------------
SELECT v.id_venda, DATE(v.data_hora) AS data, p.nome AS produto, i.quantidade,
       r.paciente, r.prescritor, CONCAT(r.crm, '/', r.uf_crm) AS crm,
       r.data_emissao, f.nome AS farmaceutico,
       IF(c.id_venda IS NULL, 'concluída', 'cancelada') AS situacao
FROM Receita r
JOIN Venda       v ON v.id_venda    = r.id_venda
JOIN Funcionario f ON f.matricula   = v.matricula_vendedor
JOIN Item_Venda  i ON i.id_venda    = v.id_venda
JOIN Lote        l ON l.id_lote     = i.id_lote
JOIN Produto     p ON p.cod_produto = l.cod_produto
LEFT JOIN Cancelamento c ON c.id_venda = v.id_venda
WHERE p.exige_prescricao = 1
ORDER BY v.data_hora;

-- Fim do DQL.
