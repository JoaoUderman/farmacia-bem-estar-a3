"""
Relatórios de gestão (RF19 a RF24). As mesmas consultas de sql/03_dql.sql,
aqui com o período escolhido na tela no lugar de @inicio e @fim.
Demonstram INNER JOIN, LEFT JOIN, GROUP BY, COUNT, SUM, AVG, HAVING,
NOT EXISTS e filtros de data (exigências do edital).
"""
from datetime import date, timedelta

import streamlit as st

from cadastros import ler


def mostrar_sql(comando):
    """Mostra o SQL executado num quadro recolhível (para a banca)."""
    with st.expander("Ver consulta ao banco de dados"):
        st.code(comando.strip(), language="sql")

# Cada relatório: (título da aba, explicação, SQL, usa período?)
RELATORIOS = [
    ("Estoque baixo",
     "Produtos ativos com saldo disponível abaixo do estoque mínimo (o que recomprar).",
     """
SELECT p.nome AS produto, p.estoque_minimo,
       COALESCE(SUM(CASE WHEN l.bloqueado = 0 AND l.validade >= CURRENT_DATE
                         THEN s.saldo END), 0) AS disponivel
FROM Produto p
LEFT JOIN Lote       l ON l.cod_produto = p.cod_produto
LEFT JOIN Saldo_Lote s ON s.id_lote     = l.id_lote
WHERE p.ativo = 1
GROUP BY p.cod_produto, p.nome, p.estoque_minimo
HAVING disponivel < p.estoque_minimo
ORDER BY disponivel - p.estoque_minimo""", False),

    ("Vencimentos",
     "Lotes com saldo vencidos ou que vencem nos próximos 30 dias.",
     """
SELECT p.nome AS produto, l.codigo_fabricacao AS lote, l.validade,
       DATEDIFF(l.validade, CURRENT_DATE) AS dias_para_vencer, s.saldo,
       CASE WHEN l.validade < CURRENT_DATE THEN 'vencido' ELSE 'vence em breve' END AS situacao
FROM Saldo_Lote s
JOIN Lote    l ON l.id_lote     = s.id_lote
JOIN Produto p ON p.cod_produto = l.cod_produto
WHERE s.saldo > 0 AND l.validade <= CURRENT_DATE + INTERVAL 30 DAY
ORDER BY l.validade""", False),

    ("Por categoria",
     "Faturamento e volume por categoria no período, sem vendas canceladas.",
     """
SELECT c.nome AS categoria,
       COUNT(DISTINCT v.id_venda)            AS qtd_vendas,
       SUM(i.quantidade)                     AS unidades,
       SUM(i.quantidade * i.preco_praticado) AS faturamento_bruto
FROM Venda v
JOIN Pagamento  pg ON pg.id_venda    = v.id_venda
JOIN Item_Venda i  ON i.id_venda     = v.id_venda
JOIN Lote       l  ON l.id_lote      = i.id_lote
JOIN Produto    p  ON p.cod_produto  = l.cod_produto
JOIN Categoria  c  ON c.id_categoria = p.id_categoria
WHERE DATE(v.data_hora) BETWEEN %s AND %s
  AND NOT EXISTS (SELECT 1 FROM Cancelamento x WHERE x.id_venda = v.id_venda)
GROUP BY c.id_categoria, c.nome
ORDER BY faturamento_bruto DESC""", True),

    ("Valor médio por venda",
     "Quantidade de vendas, valor total e valor médio por venda por vendedor no período.",
     """
SELECT f.nome AS vendedor, f.cargo,
       COUNT(*)                     AS qtd_vendas,
       SUM(r.valor_total)           AS total_vendido,
       ROUND(AVG(r.valor_total), 2) AS ticket_medio,
       MAX(r.valor_total)           AS maior_venda
FROM Venda_Resumo r
JOIN Funcionario f ON f.matricula = r.matricula_vendedor
WHERE r.situacao = 'concluída' AND DATE(r.data_hora) BETWEEN %s AND %s
GROUP BY f.matricula, f.nome, f.cargo
ORDER BY ticket_medio DESC""", True),

    ("Mais vendidos",
     "Os 5 produtos com mais unidades vendidas no período (vendas concluídas e não canceladas).",
     """
SELECT p.nome AS produto,
       SUM(i.quantidade)                     AS unidades,
       SUM(i.quantidade * i.preco_praticado) AS faturamento
FROM Item_Venda i
JOIN Pagamento pg ON pg.id_venda   = i.id_venda
JOIN Lote      l  ON l.id_lote     = i.id_lote
JOIN Produto   p  ON p.cod_produto = l.cod_produto
WHERE DATE(pg.concluida_em) BETWEEN %s AND %s
  AND NOT EXISTS (SELECT 1 FROM Cancelamento x WHERE x.id_venda = i.id_venda)
GROUP BY p.cod_produto, p.nome
ORDER BY unidades DESC, faturamento DESC
LIMIT 5""", True),

    ("Canceladas",
     "Vendas canceladas no período, com vendedor e responsável pelo cancelamento.",
     """
SELECT r.id_venda, r.data_hora AS vendida_em, x.cancelado_em,
       vend.nome AS vendedor, resp.nome AS cancelado_por,
       r.valor_total, x.justificativa
FROM Cancelamento x
JOIN Venda_Resumo r    ON r.id_venda     = x.id_venda
JOIN Funcionario  vend ON vend.matricula = r.matricula_vendedor
JOIN Funcionario  resp ON resp.matricula = x.matricula_responsavel
WHERE DATE(x.cancelado_em) BETWEEN %s AND %s
ORDER BY x.cancelado_em DESC""", True),

    ("Compras por fornecedor",
     "Total comprado de cada fornecedor e custo médio. Fornecedores sem compras também aparecem na lista.",
     """
SELECT f.razao_social,
       COUNT(DISTINCT c.id_compra)                         AS compras,
       COALESCE(SUM(i.qtd_comprada), 0)                    AS unidades,
       COALESCE(SUM(i.qtd_comprada * i.custo_unitario), 0) AS valor_total,
       ROUND(AVG(i.custo_unitario), 2)                     AS custo_medio_simples,
       ROUND(SUM(i.qtd_comprada * i.custo_unitario) / SUM(i.qtd_comprada), 2) AS custo_medio_ponderado
FROM Fornecedor f
LEFT JOIN Compra      c ON c.id_fornecedor = f.id_fornecedor
LEFT JOIN Item_Compra i ON i.id_compra     = c.id_compra
GROUP BY f.id_fornecedor, f.razao_social
ORDER BY valor_total DESC""", False),

    ("Clientes sem compra",
     "Clientes ativos sem nenhuma venda concluída (vendas em aberto ou canceladas não contam).",
     """
SELECT c.id_cliente, c.nome, c.telefone, c.email
FROM Cliente c
WHERE c.ativo = 1
  AND NOT EXISTS (SELECT 1 FROM Venda_Resumo r
                  WHERE r.id_cliente = c.id_cliente AND r.situacao = 'concluída')
ORDER BY c.nome""", False),
]


ROTULOS = {
    "qtd_vendas": "Quantidade de vendas",
    "ticket_medio": "Valor médio por venda",
    "id_venda": "Código da venda",
    "id_cliente": "Código do cliente",
    "estoque_minimo": "Estoque mínimo",
    "disponivel": "Disponível",
    "situacao": "Situação",
    "razao_social": "Razão social",
    "custo_medio_simples": "Custo médio por item",
    "custo_medio_ponderado": "Custo médio por unidade",
    "email": "E-mail",
}


def pagina_relatorios():
    c1, c2 = st.columns(2)
    inicio = c1.date_input("Data inicial", value=date.today() - timedelta(days=60), format="DD/MM/YYYY")
    fim = c2.date_input("Data final", value=date.today(), format="DD/MM/YYYY")
    st.caption("O período vale para os relatórios de vendas. Estoque, vencimentos, fornecedores e "
               "clientes mostram a situação atual.")
    if inicio > fim:
        st.warning("A data final deve ser igual ou posterior à data inicial.")
        return
    abas = st.tabs([r[0] for r in RELATORIOS])
    for aba, (titulo, explicacao, sql, usa_periodo) in zip(abas, RELATORIOS):
        with aba:
            st.caption(explicacao)
            linhas = ler(sql, (inicio, fim) if usa_periodo else ())
            if linhas:
                rotulos = {campo: ROTULOS.get(campo, campo.replace("_", " ").capitalize()) for campo in linhas[0]}
                st.dataframe(linhas, column_config=rotulos, hide_index=True, width="stretch")
            else:
                st.info("Nenhum resultado.")
            mostrar_sql(sql)
