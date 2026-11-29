-- =====================================================================
-- Farmácia Bem-Estar | Projeto A3 de Banco de Dados
-- Arquivo 02 de 03: DML (Data Manipulation Language)
--
-- Massa de demonstração FICTÍCIA (nomes, CPFs, CNPJs e códigos de barras
-- inventados). Pré-requisito: ter executado 01_ddl.sql logo antes.
--
-- Organização:
--   1. INSERT dos cadastros
--   2. INSERT das compras, lotes e recebimentos (entradas de estoque)
--   3. INSERT das vendas e pagamentos (saídas de estoque)
--   4. INSERT do cancelamento e das ocorrências (estorno, perda, ajuste)
--   5. UPDATE: exemplos de modificação
--   6. DELETE: exemplos de expurgo controlado
--
-- AS DATAS SÃO RELATIVAS AO DIA DE HOJE (@hoje). Assim, em qualquer dia
-- que o script rodar, haverá um lote vencido, um perto de vencer e vendas
-- nos últimos 60 dias, e os relatórios sempre terão o que mostrar.
--
-- Situações de teste que esta massa cria de propósito:
--   - mesmo lote recebido em duas compras com custos diferentes (lote 2)
--   - mesmo produto com custos diferentes em compras distintas (Ibuprofeno)
--   - venda usando dois lotes do mesmo produto (venda 11)
--   - vendas sem cliente (anônimas)
--   - lote vencido com saldo (Soro, lote 9) e lote perto de vencer (lote 4)
--   - lote bloqueado (Hidratante, lote 14)
--   - produtos que exigem prescrição (5 e 6), vendidos com receita (vendas 10 e 14)
--   - produto inativo sem lote (16) e produto abaixo do estoque mínimo
--   - compra ainda NÃO recebida (compra 5), para confirmar pela aplicação
--   - venda cancelada (8), perda, ajuste positivo e ajuste negativo
--   - cliente sem compras (7) e cliente inativo (8)
-- =====================================================================

USE farmacia_a3;
SET NAMES utf8mb4;

-- Exigido pelos triggers de recebimento, pagamento, cancelamento e ocorrência.
SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;

SET @hoje = CURRENT_DATE;

-- Tudo numa transação: se algum INSERT for recusado, nada fica pela metade.
START TRANSACTION;


-- =====================================================================
-- 1. CADASTROS
-- =====================================================================

INSERT INTO Categoria (id_categoria, nome, ativo) VALUES
  (1, 'Medicamentos',       1),
  (2, 'Higiene pessoal',    1),
  (3, 'Cosméticos',         1),
  (4, 'Primeiros socorros', 1);

INSERT INTO Fabricante (id_fabricante, nome, ativo) VALUES
  (1, 'Laboratório Alfa Farma',        1),
  (2, 'BioNova Genéricos',             1),
  (3, 'MedSul Farmacêutica',           1),
  (4, 'Dermacare Cosméticos',          1),
  (5, 'Higienix Produtos de Higiene',  1),
  (6, 'CuraBem Materiais Hospitalares',1);

-- Produtos 5 e 6 exigem prescrição: só saem com receita e por farmacêutico (RN13).
-- Produto 15 não tem código de barras (campo opcional).
-- Produto 16 está inativo (descontinuado).
INSERT INTO Produto
  (cod_produto, id_categoria, id_fabricante, codigo_barras, nome, descricao,
   preco_atual, estoque_minimo, exige_prescricao, ativo)
VALUES
  ( 1, 1, 1, '7890000000011', 'Paracetamol 750 mg',            'Caixa com 20 comprimidos',  8.90, 20, 0, 1),
  ( 2, 1, 2, '7890000000028', 'Dipirona 500 mg',               'Caixa com 10 comprimidos',  6.50, 20, 0, 1),
  ( 3, 1, 2, '7890000000035', 'Ibuprofeno 400 mg',             'Caixa com 10 cápsulas',    12.40, 15, 0, 1),
  ( 4, 1, 3, '7890000000042', 'Loratadina 10 mg',              'Caixa com 12 comprimidos', 14.90, 10, 0, 1),
  ( 5, 1, 1, '7890000000059', 'Amoxicilina 500 mg',            'Caixa com 21 cápsulas',    24.90, 10, 1, 1),
  ( 6, 1, 3, '7890000000066', 'Losartana Potássica 50 mg',     'Caixa com 30 comprimidos', 15.30, 10, 1, 1),
  ( 7, 4, 6, '7890000000073', 'Soro Fisiológico 0,9%',         'Frasco 500 ml',             7.80, 10, 0, 1),
  ( 8, 2, 5, '7890000000080', 'Sabonete Líquido Antisséptico', 'Frasco 250 ml',            14.50, 10, 0, 1),
  ( 9, 2, 5, '7890000000097', 'Escova Dental Macia',           'Unidade',                   9.90, 15, 0, 1),
  (10, 2, 5, '7890000000103', 'Creme Dental 90 g',             'Bisnaga 90 g',              5.90, 20, 0, 1),
  (11, 3, 4, '7890000000110', 'Protetor Solar FPS 50',         'Frasco 120 ml',            59.90,  5, 0, 1),
  (12, 3, 4, '7890000000127', 'Hidratante Corporal',           'Frasco 400 ml',            32.50,  5, 0, 1),
  (13, 4, 6, '7890000000134', 'Gaze Estéril 7,5 x 7,5 cm',     'Pacote com 10 unidades',    6.00, 10, 0, 1),
  (14, 4, 6, '7890000000141', 'Curativo Adesivo',              'Caixa com 40 unidades',    11.90, 25, 0, 1),
  (15, 4, 6, NULL,            'Esparadrapo 10 cm x 4,5 m',     'Rolo',                      8.40,  5, 0, 1),
  (16, 1, 2, '7890000000158', 'Vitamina C 1 g Efervescente',   'Tubo com 10 comprimidos',  19.90,  5, 0, 0);

-- Fornecedor 4 está inativo: o trigger impede novas compras com ele.
INSERT INTO Fornecedor (id_fornecedor, cnpj, razao_social, endereco, ativo) VALUES
  (1, '11111111000101', 'Distribuidora Farmalog Ltda',   'Av. Luís Viana Filho, 1000, Paralela, Salvador-BA', 1),
  (2, '22222222000102', 'MedEntrega Distribuidora S.A.', 'Rua do Comércio, 250, Comércio, Salvador-BA',       1),
  (3, '33333333000103', 'Cosmética Atacado Ltda',        'Av. Tancredo Neves, 620, Caminho das Árvores, Salvador-BA', 1),
  (4, '44444444000104', 'Distribuidora Antiga Ltda',     'Rua Chile, 15, Centro, Salvador-BA',                0);

-- Contatos (atributo multivalorado): o fornecedor 1 tem três.
INSERT INTO Contato_Fornecedor (id_fornecedor, tipo, valor) VALUES
  (1, 'telefone', '7133330001'),
  (1, 'telefone', '71999990101'),
  (1, 'email',    'pedidos@farmalog.exemplo'),
  (2, 'email',    'vendas@medentrega.exemplo'),
  (3, 'telefone', '7133330003');

-- Cliente 5 não informou CPF (opcional). Cliente 7 nunca comprou.
-- Cliente 8 está inativo.
INSERT INTO Cliente (id_cliente, nome, cpf, nascimento, telefone, email, endereco, ativo) VALUES
  (1, 'Mariana Souza Lima',      '10000000001', '1990-04-12', '71999990001', 'mariana.lima@email.exemplo',   'Rua Paraná, 120, Pituba, Salvador-BA',          1),
  (2, 'João Pedro Almeida',      '10000000002', '1985-09-30', '71999990002', 'joao.almeida@email.exemplo',   'Av. Oceânica, 845, Barra, Salvador-BA',         1),
  (3, 'Fernanda Ribeiro Costa',  '10000000003', '1972-01-22', '71999990003', NULL,                           'Rua da Paciência, 33, Rio Vermelho, Salvador-BA',1),
  (4, 'Carlos Eduardo Santos',   '10000000004', '1958-07-03', '71999990004', 'carlos.santos@email.exemplo',  NULL,                                            1),
  (5, 'Patrícia Gomes Oliveira', NULL,          NULL,         '71999990005', NULL,                           NULL,                                            1),
  (6, 'Rafael Nunes Barbosa',    '10000000006', '2001-03-08', '71999990006', 'rafael.nunes@email.exemplo',   'Rua Professor Pinto, 210, Imbuí, Salvador-BA',  1),
  (7, 'Luciana Martins Rocha',   '10000000007', '1966-12-01', '71999990007', NULL,                           NULL,                                            1),
  (8, 'Thiago Ferreira Dias',    '10000000008', '1999-06-25', NULL,          'thiago.dias@email.exemplo',    NULL,                                            0);

-- Funcionária 5 foi desligada (inativa): não pode registrar operações.
INSERT INTO Funcionario (matricula, nome, cpf, cargo, data_admissao, ativo) VALUES
  (1, 'Ana Paula Moreira',    '20000000001', 'Farmacêutico',      '2024-02-01', 1),
  (2, 'Bruno Henrique Silva', '20000000002', 'Atendente',         '2025-03-10', 1),
  (3, 'Camila Torres Reis',   '20000000003', 'Operador de caixa', '2025-06-02', 1),
  (4, 'Diego Lopes Cardoso',  '20000000004', 'Gerente',           '2023-08-15', 1),
  (5, 'Elisa Campos Vieira',  '20000000005', 'Atendente',         '2024-05-20', 0);


-- =====================================================================
-- 2. COMPRAS, LOTES E RECEBIMENTOS
-- Fluxo: Compra -> Item_Compra -> Lote -> Distribuicao -> Recebimento.
-- O estoque só aumenta quando o Recebimento é inserido (RN09).
-- =====================================================================

INSERT INTO Compra (id_compra, id_fornecedor, matricula_registro, data_compra) VALUES
  (1, 1, 4, @hoje - INTERVAL 90 DAY),
  (2, 2, 4, @hoje - INTERVAL 85 DAY),
  (3, 3, 1, @hoje - INTERVAL 80 DAY),
  (4, 1, 4, @hoje - INTERVAL 60 DAY),
  (5, 2, 4, @hoje - INTERVAL 2 DAY);    -- ainda não recebida

-- Ibuprofeno (produto 3) aparece nas compras 1 e 2 com custos diferentes.
-- Paracetamol (produto 1) aparece nas compras 1 e 4.
INSERT INTO Item_Compra (id_compra, linha, cod_produto, qtd_comprada, custo_unitario) VALUES
  (1, 1,  1, 100,  3.10),
  (1, 2,  2,  80,  2.20),
  (1, 3,  3,  40,  4.80),
  (1, 4,  7,  30,  3.00),
  (2, 1,  4,  30,  5.50),
  (2, 2,  5,  20,  9.80),
  (2, 3,  6,  40,  5.10),
  (2, 4,  3,  30,  4.60),
  (3, 1,  8,  30,  5.60),
  (3, 2,  9,  40,  3.20),
  (3, 3, 10,  50,  2.10),
  (3, 4, 11,  12, 28.00),
  (3, 5, 12,  10, 14.00),
  (4, 1, 13,  40,  2.50),
  (4, 2, 14,  25,  4.90),
  (4, 3, 15,  15,  3.30),
  (4, 4,  1,  50,  3.25),
  (5, 1,  2,  40,  2.30);

-- Lote 4: vence em 25 dias. Lote 9: venceu há 5 dias.
INSERT INTO Lote (id_lote, cod_produto, codigo_fabricacao, fabricado_em, validade, bloqueado) VALUES
  ( 1,  1, 'PAR2601A', @hoje - INTERVAL 200 DAY, @hoje + INTERVAL  400 DAY, 0),
  ( 2,  1, 'PAR2604B', @hoje - INTERVAL 120 DAY, @hoje + INTERVAL  600 DAY, 0),
  ( 3,  2, 'DIP2602A', @hoje - INTERVAL 150 DAY, @hoje + INTERVAL  500 DAY, 0),
  ( 4,  3, 'IBU2510A', @hoje - INTERVAL 300 DAY, @hoje + INTERVAL   25 DAY, 0),
  ( 5,  3, 'IBU2605B', @hoje - INTERVAL 100 DAY, @hoje + INTERVAL  700 DAY, 0),
  ( 6,  4, 'LOR2603A', @hoje - INTERVAL 150 DAY, @hoje + INTERVAL  300 DAY, 0),
  ( 7,  5, 'AMX2603A', @hoje - INTERVAL 150 DAY, @hoje + INTERVAL  400 DAY, 0),
  ( 8,  6, 'LOS2511A', @hoje - INTERVAL 250 DAY, @hoje + INTERVAL  365 DAY, 0),
  ( 9,  7, 'SOR2509A', @hoje - INTERVAL 400 DAY, @hoje - INTERVAL    5 DAY, 0),
  (10,  8, 'SAB2606A', @hoje - INTERVAL  90 DAY, @hoje + INTERVAL  700 DAY, 0),
  (11,  9, 'ESC2605A', @hoje - INTERVAL 100 DAY, @hoje + INTERVAL 1500 DAY, 0),
  (12, 10, 'CRE2606A', @hoje - INTERVAL  90 DAY, @hoje + INTERVAL  600 DAY, 0),
  (13, 11, 'PRO2608A', @hoje - INTERVAL  80 DAY, @hoje + INTERVAL  650 DAY, 0),
  (14, 12, 'HID2607A', @hoje - INTERVAL  85 DAY, @hoje + INTERVAL  550 DAY, 0),
  (15, 13, 'GAZ2607A', @hoje - INTERVAL  70 DAY, @hoje + INTERVAL 1000 DAY, 0),
  (16, 14, 'CUR2607A', @hoje - INTERVAL  70 DAY, @hoje + INTERVAL  900 DAY, 0),
  (17, 15, 'ESP2607A', @hoje - INTERVAL  70 DAY, @hoje + INTERVAL 1000 DAY, 0);

-- Distribuição das linhas nos lotes. A soma por linha deve bater com a
-- quantidade comprada, senão o Recebimento é recusado (RN07).
--   Compra 1, linha 1: 100 unidades divididas em lote 1 (60) e lote 2 (40).
--   Compra 4, linha 4: mais 50 unidades do MESMO lote 2 (RN08).
INSERT INTO Distribuicao (id_compra, linha, id_lote, qtd_recebida) VALUES
  (1, 1,  1, 60),
  (1, 1,  2, 40),
  (1, 2,  3, 80),
  (1, 3,  4, 40),
  (1, 4,  9, 30),
  (2, 1,  6, 30),
  (2, 2,  7, 20),
  (2, 3,  8, 40),
  (2, 4,  5, 30),
  (3, 1, 10, 30),
  (3, 2, 11, 40),
  (3, 3, 12, 50),
  (3, 4, 13, 12),
  (3, 5, 14, 10),
  (4, 1, 15, 40),
  (4, 2, 16, 25),
  (4, 3, 17, 15),
  (4, 4,  2, 50);

-- Confirmação das compras 1 a 4. A compra 5 fica pendente: o lote e a
-- validade dela são informados na tela Receber compra, quando a mercadoria chega.
INSERT INTO Recebimento (id_compra, confirmado_em, matricula_confirmacao) VALUES
  (1, TIMESTAMP(@hoje - INTERVAL 89 DAY, '09:00:00'), 1),
  (2, TIMESTAMP(@hoje - INTERVAL 84 DAY, '10:30:00'), 1),
  (3, TIMESTAMP(@hoje - INTERVAL 80 DAY, '15:00:00'), 2),
  (4, TIMESTAMP(@hoje - INTERVAL 58 DAY, '08:45:00'), 1);


-- =====================================================================
-- 3. VENDAS
-- Fluxo: Venda -> Item_Venda -> Pagamento. O Pagamento conclui a venda e
-- o trigger confere validade, saldo, prescrição e valor (RN10 a RN16).
-- preco_praticado = preço do produto NO DIA da venda.
-- =====================================================================

INSERT INTO Venda (id_venda, data_hora, matricula_vendedor, id_cliente, desconto_fixo) VALUES
  ( 1, TIMESTAMP(@hoje - INTERVAL 60 DAY, '10:15:00'), 2, 1,    0.00),
  ( 2, TIMESTAMP(@hoje - INTERVAL 58 DAY, '11:20:00'), 3, NULL, 0.00),
  ( 3, TIMESTAMP(@hoje - INTERVAL 55 DAY, '09:40:00'), 2, 2,    0.00),
  ( 4, TIMESTAMP(@hoje - INTERVAL 50 DAY, '16:05:00'), 1, 3,    5.00),
  ( 5, TIMESTAMP(@hoje - INTERVAL 45 DAY, '18:30:00'), 3, NULL, 0.00),
  ( 6, TIMESTAMP(@hoje - INTERVAL 40 DAY, '10:00:00'), 2, 4,    0.00),
  ( 7, TIMESTAMP(@hoje - INTERVAL 35 DAY, '14:25:00'), 1, 1,    2.00),
  ( 8, TIMESTAMP(@hoje - INTERVAL 30 DAY, '08:50:00'), 3, 5,    0.00),
  ( 9, TIMESTAMP(@hoje - INTERVAL 28 DAY, '19:10:00'), 2, NULL, 0.00),
  (10, TIMESTAMP(@hoje - INTERVAL 25 DAY, '13:35:00'), 1, 6,    0.00),
  (11, TIMESTAMP(@hoje - INTERVAL 20 DAY, '10:45:00'), 2, 2,    0.00),
  (12, TIMESTAMP(@hoje - INTERVAL 15 DAY, '15:15:00'), 3, 3,    0.00),
  (13, TIMESTAMP(@hoje - INTERVAL 12 DAY, '11:05:00'), 2, NULL, 0.00),
  (14, TIMESTAMP(@hoje - INTERVAL 10 DAY, '17:40:00'), 1, 4,    3.00),
  (15, TIMESTAMP(@hoje - INTERVAL  7 DAY, '09:30:00'), 3, 1,    0.00),
  (16, TIMESTAMP(@hoje - INTERVAL  5 DAY, '12:20:00'), 2, 6,    0.00),
  (17, TIMESTAMP(@hoje - INTERVAL  3 DAY, '16:55:00'), 2, NULL, 0.00),
  (18, TIMESTAMP(@hoje - INTERVAL  1 DAY, '10:10:00'), 3, 5,    0.00);

-- (venda, linha, lote, quantidade, preço praticado)
-- Venda 11 usa dois lotes do mesmo produto (Ibuprofeno, lotes 4 e 5).
-- Vendas 10 e 14 (farmacêutica Ana) levam Amoxicilina e Losartana, com receita.
INSERT INTO Item_Venda (id_venda, linha, id_lote, quantidade, preco_praticado) VALUES
  ( 1, 1,  1, 2,  8.90), ( 1, 2, 10, 1, 14.50),
  ( 2, 1,  3, 1,  6.50), ( 2, 2, 11, 2,  9.90),
  ( 3, 1,  4, 1, 12.40), ( 3, 2,  9, 1,  7.80),
  ( 4, 1, 13, 1, 59.90), ( 4, 2, 12, 2,  5.90),
  ( 5, 1,  1, 1,  8.90), ( 5, 2, 15, 2,  6.00),
  ( 6, 1,  6, 1, 14.90), ( 6, 2,  3, 2,  6.50),
  ( 7, 1, 16, 1, 11.90), ( 7, 2, 17, 1,  8.40), ( 7, 3, 15, 1, 6.00),
  ( 8, 1,  1, 3,  8.90),
  ( 9, 1, 11, 1,  9.90), ( 9, 2, 12, 1,  5.90), ( 9, 3, 10, 1, 14.50),
  (10, 1, 13, 1, 59.90), (10, 2,  7, 1, 24.90),
  (11, 1,  4, 2, 12.40), (11, 2,  5, 1, 12.40),
  (12, 1,  9, 2,  7.80),
  (13, 1,  2, 2,  8.90), (13, 2,  3, 1,  6.50),
  (14, 1,  6, 2, 14.90), (14, 2, 16, 1, 11.90), (14, 3,  8, 1, 15.30),
  (15, 1, 10, 2, 14.50),
  (16, 1,  1, 1,  8.90), (16, 2, 12, 3,  5.90),
  (17, 1, 15, 3,  6.00), (17, 2, 16, 2, 11.90),
  (18, 1, 11, 1,  9.90), (18, 2,  5, 1, 12.40);

-- Receitas das vendas com produto controlado (RN13). Na venda 14 o cliente
-- compra para a mãe, então o paciente é outra pessoa. Têm de entrar ANTES do
-- pagamento: emitida há no máximo 30 dias e venda feita por farmacêutico.
INSERT INTO Receita (id_venda, prescritor, crm, uf_crm, paciente, data_emissao) VALUES
  (10, 'Dr. Ricardo Mendes Lima', '12345', 'BA', 'Rafael Nunes Barbosa', @hoje - INTERVAL 27 DAY),
  (14, 'Dra. Helena Duarte',      '67890', 'BA', 'Iracema Santos',      @hoje - INTERVAL 12 DAY);

-- Pagamentos: o valor pago tem de ser exatamente bruto − desconto, senão
-- o trigger recusa. Por isso o valor é CALCULADO a partir dos itens, numa
-- tabela temporária (o trigger trava a tabela Venda, então o INSERT não
-- pode ler Venda diretamente). O meio de pagamento alterna entre os quatro.
CREATE TEMPORARY TABLE tmp_valor_venda AS
SELECT v.id_venda,
       v.data_hora + INTERVAL 2 MINUTE                      AS concluida_em,
       SUM(i.quantidade * i.preco_praticado) - v.desconto_fixo AS valor
FROM Venda v
JOIN Item_Venda i USING (id_venda)
GROUP BY v.id_venda, v.data_hora, v.desconto_fixo;

INSERT INTO Pagamento (id_venda, concluida_em, meio, valor_pago)
SELECT id_venda, concluida_em,
       ELT(1 + MOD(id_venda, 4), 'credito', 'pix', 'dinheiro', 'debito'),
       valor
FROM tmp_valor_venda
ORDER BY id_venda;

DROP TEMPORARY TABLE tmp_valor_venda;


-- =====================================================================
-- 4. CANCELAMENTO E OCORRÊNCIAS DE ESTOQUE
-- =====================================================================

-- Venda 8 cancelada pelo gerente. A venda continua no banco; a view
-- Movimentacao_Estoque passa a mostrar um "estorno" devolvendo as 3 unidades.
INSERT INTO Cancelamento (id_venda, cancelado_em, matricula_responsavel, justificativa) VALUES
  (8, TIMESTAMP(@hoje - INTERVAL 30 DAY, '09:30:00'), 4, 'Cliente desistiu da compra logo após o pagamento');

INSERT INTO Ocorrencia_Estoque (id_lote, matricula_responsavel, data_hora, natureza, quantidade, motivo) VALUES
  ( 9, 4, TIMESTAMP(@hoje - INTERVAL 20 DAY, '18:00:00'), 'perda',           5, 'Frascos danificados no transporte interno'),
  (11, 4, TIMESTAMP(@hoje - INTERVAL  8 DAY, '19:00:00'), 'ajuste negativo', 1, 'Conferência física: unidade extraviada'),
  (12, 1, TIMESTAMP(@hoje - INTERVAL  6 DAY, '19:00:00'), 'ajuste positivo', 1, 'Conferência física: unidade não registrada');

COMMIT;


-- =====================================================================
-- 5. UPDATE: exemplos de modificação
-- =====================================================================

-- 5.1 Reajuste de preço (cenário de teste CT05). As vendas antigas do
-- Paracetamol continuam com 8,90 em Item_Venda.preco_praticado (RN14).
UPDATE Produto SET preco_atual = 9.40 WHERE cod_produto = 1;

-- 5.2 Bloqueio de lote: embalagens do Hidratante chegaram avariadas e o
-- lote fica retido. O saldo físico continua, mas não pode ser vendido.
UPDATE Lote SET bloqueado = 1 WHERE id_lote = 14;

-- 5.3 Atualização cadastral de cliente.
UPDATE Cliente SET email = 'fernanda.costa@email.exemplo' WHERE id_cliente = 3;


-- =====================================================================
-- 6. DELETE: expurgo controlado
-- =====================================================================

-- 6.1 Contato provisório de fornecedor (exclusão física sem impacto no
-- histórico: nenhuma tabela referencia contatos).
INSERT INTO Contato_Fornecedor (id_fornecedor, tipo, valor) VALUES (2, 'telefone', '0000-0000');
DELETE FROM Contato_Fornecedor WHERE id_fornecedor = 2 AND tipo = 'telefone' AND valor = '0000-0000';

-- 6.2 Venda EM ABERTO (sem pagamento) que o cliente desistiu antes de
-- pagar: pode ser apagada, porque ainda não é histórico. Já uma venda
-- concluída não pode: os triggers e as FKs impedem.
START TRANSACTION;
INSERT INTO Venda (id_venda, data_hora, matricula_vendedor, id_cliente, desconto_fixo)
  VALUES (19, NOW(), 2, NULL, 0.00);
INSERT INTO Item_Venda (id_venda, linha, id_lote, quantidade, preco_praticado)
  VALUES (19, 1, 10, 1, 14.50);
DELETE FROM Item_Venda WHERE id_venda = 19;
DELETE FROM Venda      WHERE id_venda = 19;
COMMIT;

-- 6.3 O que o banco RECUSA (descomente uma linha por vez para demonstrar):
-- DELETE FROM Venda WHERE id_venda = 1;          -- erro 1451: venda tem itens e pagamento (FK)
-- DELETE FROM Pagamento WHERE id_venda = 1;      -- erro 1644: Evento histórico imutável
-- UPDATE Item_Venda SET quantidade = 99 WHERE id_venda = 1 AND linha = 1; -- erro 1644: Operação já confirmada
-- INSERT INTO Cancelamento VALUES (8, NOW(), 4, 'De novo');               -- erro 1062: já cancelada
-- Venda de Amoxicilina sem receita (rode as três linhas juntas): erro 1644, exige receita
-- INSERT INTO Venda VALUES (20, NOW(), 1, NULL, 0); INSERT INTO Item_Venda VALUES (20, 1, 7, 1, 24.90);
-- INSERT INTO Pagamento VALUES (20, NOW(), 'pix', 24.90);
-- INSERT INTO Compra (id_fornecedor, matricula_registro, data_compra) VALUES (4, 4, CURRENT_DATE); -- fornecedor inativo

-- Conferência rápida: saldo físico de cada lote depois da carga.
SELECT id_lote, cod_produto, validade, saldo FROM Saldo_Lote ORDER BY id_lote;

-- Fim do DML. Próximo passo: 03_dql.sql (consultas).
