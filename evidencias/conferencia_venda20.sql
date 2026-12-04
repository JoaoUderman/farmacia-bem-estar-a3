USE farmacia_a3;
SELECT v.id_venda, v.data_hora, f.nome AS vendedor, f.cargo
FROM Venda v JOIN Funcionario f ON f.matricula = v.matricula_vendedor WHERE v.id_venda = 20;
SELECT * FROM Receita WHERE id_venda = 20;
SELECT * FROM Item_Venda WHERE id_venda = 20;
SELECT * FROM Pagamento WHERE id_venda = 20;
SELECT id_lote, saldo FROM Saldo_Lote WHERE id_lote = 7;
