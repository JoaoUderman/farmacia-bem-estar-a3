-- ============================================================
-- Farmácia Bem-Estar - Projeto A3
-- 01 - DDL: cria o banco, as tabelas, índices, views e triggers.
-- Rodar o arquivo inteiro no Workbench. ATENÇÃO: apaga e recria tudo.
-- ============================================================

-- 1. BANCO DE DADOS
CREATE DATABASE IF NOT EXISTS farmacia_a3
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE farmacia_a3;
SET NAMES utf8mb4;
SET default_storage_engine = InnoDB;

-- Os triggers de estoque só aceitam este nível de isolamento.
SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;

-- 2. LIMPEZA (views primeiro, depois tabelas filhas antes das mães)
DROP VIEW IF EXISTS Venda_Resumo;
DROP VIEW IF EXISTS Saldo_Lote;
DROP VIEW IF EXISTS Movimentacao_Estoque;

DROP TABLE IF EXISTS Ocorrencia_Estoque;
DROP TABLE IF EXISTS Cancelamento;
DROP TABLE IF EXISTS Pagamento;
DROP TABLE IF EXISTS Receita;
DROP TABLE IF EXISTS Item_Venda;
DROP TABLE IF EXISTS Venda;
DROP TABLE IF EXISTS Recebimento;
DROP TABLE IF EXISTS Distribuicao;
DROP TABLE IF EXISTS Lote;
DROP TABLE IF EXISTS Item_Compra;
DROP TABLE IF EXISTS Compra;
DROP TABLE IF EXISTS Funcionario;
DROP TABLE IF EXISTS Cliente;
DROP TABLE IF EXISTS Contato_Fornecedor;
DROP TABLE IF EXISTS Fornecedor;
DROP TABLE IF EXISTS Produto;
DROP TABLE IF EXISTS Fabricante;
DROP TABLE IF EXISTS Categoria;

-- ============================================================
-- 3. TABELAS  (ativo = exclusão lógica: cadastro com histórico não é apagado)
-- ============================================================

-- 3.1 Catálogo

CREATE TABLE Categoria (
  id_categoria INT NOT NULL AUTO_INCREMENT,
  nome VARCHAR(150) NOT NULL,
  ativo BOOLEAN NOT NULL CHECK (ativo IN (0,1)),
  PRIMARY KEY (id_categoria)
);

CREATE TABLE Fabricante (
  id_fabricante INT NOT NULL AUTO_INCREMENT,
  nome VARCHAR(150) NOT NULL,
  ativo BOOLEAN NOT NULL CHECK (ativo IN (0,1)),
  PRIMARY KEY (id_fabricante)
);

-- O estoque não fica no produto: é calculado pelos lotes (Saldo_Lote).
-- preco_atual é o preço de hoje; o preço da venda fica em Item_Venda.
CREATE TABLE Produto (
  cod_produto INT NOT NULL AUTO_INCREMENT,
  id_categoria INT NOT NULL,
  id_fabricante INT NOT NULL,
  codigo_barras VARCHAR(40) NULL,
  nome VARCHAR(150) NOT NULL,
  descricao VARCHAR(255) NOT NULL,
  preco_atual DECIMAL(12,2) NOT NULL,
  estoque_minimo INT NOT NULL,
  exige_prescricao BOOLEAN NOT NULL CHECK (exige_prescricao IN (0,1)),
  ativo BOOLEAN NOT NULL CHECK (ativo IN (0,1)),
  PRIMARY KEY (cod_produto),
  FOREIGN KEY (id_categoria) REFERENCES Categoria (id_categoria),
  FOREIGN KEY (id_fabricante) REFERENCES Fabricante (id_fabricante),
  UNIQUE (codigo_barras),
  CHECK (preco_atual >= 0 AND estoque_minimo >= 0)
);

-- 3.2 Fornecedores

CREATE TABLE Fornecedor (
  id_fornecedor INT NOT NULL AUTO_INCREMENT,
  cnpj CHAR(14) NOT NULL,
  razao_social VARCHAR(150) NOT NULL,
  endereco VARCHAR(255) NOT NULL,
  ativo BOOLEAN NOT NULL CHECK (ativo IN (0,1)),
  PRIMARY KEY (id_fornecedor),
  UNIQUE (cnpj)
);

-- Contatos do fornecedor (atributo multivalorado -> tabela própria)
CREATE TABLE Contato_Fornecedor (
  id_fornecedor INT NOT NULL,
  tipo VARCHAR(20) NOT NULL,          -- ex.: telefone, email
  valor VARCHAR(160) NOT NULL,
  PRIMARY KEY (id_fornecedor, tipo, valor),
  FOREIGN KEY (id_fornecedor) REFERENCES Fornecedor (id_fornecedor)
);

-- 3.3 Pessoas

-- Cliente é opcional na venda. CPF opcional, mas único quando informado.
CREATE TABLE Cliente (
  id_cliente INT NOT NULL AUTO_INCREMENT,
  nome VARCHAR(150) NOT NULL,
  cpf CHAR(11) NULL,
  nascimento DATE NULL,
  telefone VARCHAR(25) NULL,
  email VARCHAR(160) NULL,
  endereco VARCHAR(255) NULL,
  ativo BOOLEAN NOT NULL CHECK (ativo IN (0,1)),
  PRIMARY KEY (id_cliente),
  UNIQUE (cpf)
);

CREATE TABLE Funcionario (
  matricula INT NOT NULL AUTO_INCREMENT,
  nome VARCHAR(150) NOT NULL,
  cpf CHAR(11) NOT NULL,
  cargo VARCHAR(80) NOT NULL,
  data_admissao DATE NOT NULL,
  ativo BOOLEAN NOT NULL CHECK (ativo IN (0,1)),
  PRIMARY KEY (matricula),
  UNIQUE (cpf),
  CONSTRAINT ck_funcionario_cargo
    CHECK (cargo IN ('Atendente', 'Operador de caixa', 'Gerente', 'Farmacêutico'))
);

-- 3.4 Compras e lotes

CREATE TABLE Compra (
  id_compra INT NOT NULL AUTO_INCREMENT,
  id_fornecedor INT NOT NULL,
  matricula_registro INT NOT NULL,
  data_compra DATE NOT NULL,
  PRIMARY KEY (id_compra),
  FOREIGN KEY (id_fornecedor) REFERENCES Fornecedor (id_fornecedor),
  FOREIGN KEY (matricula_registro) REFERENCES Funcionario (matricula)
);

-- O custo fica no item: cada compra guarda o seu (RN06).
CREATE TABLE Item_Compra (
  id_compra INT NOT NULL,
  linha INT NOT NULL,
  cod_produto INT NOT NULL,
  qtd_comprada INT NOT NULL,
  custo_unitario DECIMAL(12,2) NOT NULL,
  PRIMARY KEY (id_compra, linha),
  FOREIGN KEY (id_compra) REFERENCES Compra (id_compra),
  FOREIGN KEY (cod_produto) REFERENCES Produto (cod_produto),
  CHECK (linha > 0 AND qtd_comprada > 0 AND custo_unitario > 0)
);

-- A validade é do lote, não do produto. Mesmo código de lote = mesmo lote (RN08).
CREATE TABLE Lote (
  id_lote INT NOT NULL AUTO_INCREMENT,
  cod_produto INT NOT NULL,
  codigo_fabricacao VARCHAR(60) NOT NULL,
  fabricado_em DATE NULL,
  validade DATE NOT NULL,
  bloqueado BOOLEAN NOT NULL CHECK (bloqueado IN (0,1)),
  PRIMARY KEY (id_lote),
  FOREIGN KEY (cod_produto) REFERENCES Produto (cod_produto),
  UNIQUE (cod_produto, codigo_fabricacao),
  CHECK (fabricado_em IS NULL OR fabricado_em <= validade)
);

-- Quanto de cada item da compra entrou em cada lote (N:N item x lote).
CREATE TABLE Distribuicao (
  id_compra INT NOT NULL,
  linha INT NOT NULL,
  id_lote INT NOT NULL,
  qtd_recebida INT NOT NULL,
  PRIMARY KEY (id_compra, linha, id_lote),
  FOREIGN KEY (id_compra, linha) REFERENCES Item_Compra (id_compra, linha),
  FOREIGN KEY (id_lote) REFERENCES Lote (id_lote),
  CHECK (qtd_recebida > 0)
);

-- Só depois do recebimento a compra entra no estoque (RN09).
CREATE TABLE Recebimento (
  id_compra INT NOT NULL,
  confirmado_em DATETIME NOT NULL,
  matricula_confirmacao INT NOT NULL,
  PRIMARY KEY (id_compra),
  FOREIGN KEY (id_compra) REFERENCES Compra (id_compra),
  FOREIGN KEY (matricula_confirmacao) REFERENCES Funcionario (matricula)
);

-- 3.5 Vendas

-- Cliente opcional; desconto em valor fixo (RN15).
CREATE TABLE Venda (
  id_venda INT NOT NULL AUTO_INCREMENT,
  data_hora DATETIME NOT NULL,
  matricula_vendedor INT NOT NULL,
  id_cliente INT NULL,
  desconto_fixo DECIMAL(12,2) NOT NULL,
  PRIMARY KEY (id_venda),
  FOREIGN KEY (matricula_vendedor) REFERENCES Funcionario (matricula),
  FOREIGN KEY (id_cliente) REFERENCES Cliente (id_cliente),
  CHECK (desconto_fixo >= 0)
);

-- Cada linha sai de um lote. preco_praticado = preço do dia da venda (RN14).
CREATE TABLE Item_Venda (
  id_venda INT NOT NULL,
  linha INT NOT NULL,
  id_lote INT NOT NULL,
  quantidade INT NOT NULL,
  preco_praticado DECIMAL(12,2) NOT NULL,
  PRIMARY KEY (id_venda, linha),
  FOREIGN KEY (id_venda) REFERENCES Venda (id_venda),
  FOREIGN KEY (id_lote) REFERENCES Lote (id_lote),
  CHECK (linha > 0 AND quantidade > 0 AND preco_praticado >= 0)
);

-- Receita da venda de produto que exige prescrição (RN13).
-- Uma receita por venda. O paciente pode não ser o cliente cadastrado.
CREATE TABLE Receita (
  id_venda INT NOT NULL,
  prescritor VARCHAR(150) NOT NULL,
  crm VARCHAR(10) NOT NULL,
  uf_crm CHAR(2) NOT NULL,
  paciente VARCHAR(150) NOT NULL,
  data_emissao DATE NOT NULL,
  PRIMARY KEY (id_venda),
  FOREIGN KEY (id_venda) REFERENCES Venda (id_venda),
  CHECK (crm REGEXP '^[0-9]{4,10}$' AND uf_crm REGEXP '^[A-Z]{2}$'),
  CHECK (CHAR_LENGTH(TRIM(prescritor)) > 0 AND CHAR_LENGTH(TRIM(paciente)) > 0)
);

-- Pagamento = venda concluída. Um meio por venda (RN16).
CREATE TABLE Pagamento (
  id_venda INT NOT NULL,
  concluida_em DATETIME NOT NULL,
  meio VARCHAR(15) NOT NULL,
  valor_pago DECIMAL(12,2) NOT NULL,
  PRIMARY KEY (id_venda),
  FOREIGN KEY (id_venda) REFERENCES Venda (id_venda),
  CHECK (meio IN ('dinheiro','pix','debito','credito') AND valor_pago >= 0)
);

-- Cancelamento integral; a venda não é apagada (RN19).
CREATE TABLE Cancelamento (
  id_venda INT NOT NULL,
  cancelado_em DATETIME NOT NULL,
  matricula_responsavel INT NOT NULL,
  justificativa VARCHAR(255) NOT NULL,
  PRIMARY KEY (id_venda),
  FOREIGN KEY (id_venda) REFERENCES Pagamento (id_venda),
  FOREIGN KEY (matricula_responsavel) REFERENCES Funcionario (matricula),
  CHECK (CHAR_LENGTH(TRIM(justificativa)) > 0)
);

-- 3.6 Ocorrências de estoque

-- Perdas e ajustes, sempre com motivo e responsável (RN22).
CREATE TABLE Ocorrencia_Estoque (
  id_ocorrencia INT NOT NULL AUTO_INCREMENT,
  id_lote INT NOT NULL,
  matricula_responsavel INT NOT NULL,
  data_hora DATETIME NOT NULL,
  natureza VARCHAR(20) NOT NULL,
  quantidade INT NOT NULL,
  motivo VARCHAR(255) NOT NULL,
  PRIMARY KEY (id_ocorrencia),
  FOREIGN KEY (id_lote) REFERENCES Lote (id_lote),
  FOREIGN KEY (matricula_responsavel) REFERENCES Funcionario (matricula),
  CHECK (natureza IN ('perda','ajuste positivo','ajuste negativo') AND quantidade > 0 AND CHAR_LENGTH(TRIM(motivo)) > 0)
);

-- ============================================================
-- 4. ÍNDICES DE BUSCA
-- ============================================================
ALTER TABLE Lote ADD INDEX ix_lote_validade (validade);
CREATE INDEX ix_venda_data ON Venda (data_hora);
CREATE INDEX ix_compra_data ON Compra (data_compra);
CREATE INDEX ix_produto_nome ON Produto (nome);
CREATE INDEX ix_cliente_nome ON Cliente (nome);

-- ============================================================
-- 5. VIEWS
-- ============================================================

-- Todo evento que mexe no estoque. variacao > 0 entra, < 0 sai.
CREATE VIEW Movimentacao_Estoque AS
SELECT d.id_lote, r.confirmado_em AS data_hora, r.matricula_confirmacao AS matricula,
       'entrada' AS natureza, d.qtd_recebida AS variacao, d.id_compra AS origem, d.linha, 'Recebimento integral' AS motivo
FROM Distribuicao d JOIN Recebimento r USING (id_compra)
UNION ALL
SELECT i.id_lote, p.concluida_em, v.matricula_vendedor, 'saida', -i.quantidade, i.id_venda, i.linha, 'Venda concluída'
FROM Item_Venda i JOIN Pagamento p USING (id_venda) JOIN Venda v USING (id_venda)
UNION ALL
SELECT i.id_lote, c.cancelado_em, c.matricula_responsavel, 'estorno', i.quantidade, i.id_venda, i.linha, c.justificativa
FROM Item_Venda i JOIN Cancelamento c USING (id_venda)
UNION ALL
SELECT id_lote, data_hora, matricula_responsavel, natureza,
       IF(natureza='ajuste positivo', quantidade, -quantidade), id_ocorrencia, NULL, motivo
FROM Ocorrencia_Estoque;

-- Saldo de cada lote = soma das movimentações.
CREATE VIEW Saldo_Lote AS
SELECT l.id_lote, l.cod_produto, l.validade, COALESCE(SUM(m.variacao),0) AS saldo
FROM Lote l LEFT JOIN Movimentacao_Estoque m USING (id_lote)
GROUP BY l.id_lote, l.cod_produto, l.validade;

-- Totais e situação de cada venda (em aberto / concluída / cancelada).
CREATE VIEW Venda_Resumo AS
SELECT v.id_venda, v.data_hora, v.matricula_vendedor, v.id_cliente, v.desconto_fixo,
       COALESCE(SUM(i.quantidade * i.preco_praticado), 0)                 AS valor_bruto,
       COALESCE(SUM(i.quantidade * i.preco_praticado), 0) - v.desconto_fixo AS valor_total,
       p.meio, p.concluida_em, c.cancelado_em,
       CASE WHEN c.id_venda IS NOT NULL THEN 'cancelada'
            WHEN p.id_venda IS NOT NULL THEN 'concluída'
            ELSE 'em aberto' END                                         AS situacao
FROM Venda v
LEFT JOIN Item_Venda   i ON i.id_venda = v.id_venda
LEFT JOIN Pagamento    p ON p.id_venda = v.id_venda
LEFT JOIN Cancelamento c ON c.id_venda = v.id_venda
GROUP BY v.id_venda, v.data_hora, v.matricula_vendedor, v.id_cliente, v.desconto_fixo,
         p.id_venda, p.meio, p.concluida_em, c.id_venda, c.cancelado_em;

-- ============================================================
-- 6. TRIGGERS  (SIGNAL '45000' cancela o comando quando a regra é violada)
-- ============================================================
DELIMITER //

-- Compras

-- RN04/RN18: fornecedor e funcionário ativos.
CREATE TRIGGER trg_Compra_INSERT BEFORE INSERT ON Compra
FOR EACH ROW
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Fornecedor WHERE id_fornecedor=NEW.id_fornecedor AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Fornecedor deve estar ativo';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=NEW.matricula_registro AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Funcionario deve estar ativo';
  END IF;
END//

-- RN23: compra recebida não muda mais.
CREATE TRIGGER trg_Compra_UPDATE BEFORE UPDATE ON Compra
FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM Recebimento WHERE id_compra=OLD.id_compra LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM Fornecedor WHERE id_fornecedor=NEW.id_fornecedor AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Fornecedor deve estar ativo';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=NEW.matricula_registro AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Funcionario deve estar ativo';
  END IF;
END//

-- RN23: itens de compra recebida ficam congelados.
CREATE TRIGGER trg_Item_Compra_INSERT BEFORE INSERT ON Item_Compra
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_compra INTO travado FROM Compra WHERE id_compra=NEW.id_compra FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Recebimento WHERE id_compra=NEW.id_compra LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

CREATE TRIGGER trg_Item_Compra_UPDATE BEFORE UPDATE ON Item_Compra
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  IF NEW.id_compra <> OLD.id_compra THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A operação de origem é imutável';
  END IF;
  SELECT id_compra INTO travado FROM Compra WHERE id_compra=NEW.id_compra FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Recebimento WHERE id_compra=NEW.id_compra LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

CREATE TRIGGER trg_Item_Compra_DELETE BEFORE DELETE ON Item_Compra
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_compra INTO travado FROM Compra WHERE id_compra=OLD.id_compra FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Recebimento WHERE id_compra=OLD.id_compra LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

-- RN23: idem para a distribuição nos lotes.
CREATE TRIGGER trg_Distribuicao_INSERT BEFORE INSERT ON Distribuicao
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_compra INTO travado FROM Compra WHERE id_compra=NEW.id_compra FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Recebimento WHERE id_compra=NEW.id_compra LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

CREATE TRIGGER trg_Distribuicao_UPDATE BEFORE UPDATE ON Distribuicao
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  IF NEW.id_compra <> OLD.id_compra THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A operação de origem é imutável';
  END IF;
  SELECT id_compra INTO travado FROM Compra WHERE id_compra=NEW.id_compra FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Recebimento WHERE id_compra=NEW.id_compra LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

CREATE TRIGGER trg_Distribuicao_DELETE BEFORE DELETE ON Distribuicao
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_compra INTO travado FROM Compra WHERE id_compra=OLD.id_compra FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Recebimento WHERE id_compra=OLD.id_compra LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

-- RN07/RN09: recebimento só com compra completa e lotes do produto certo.
CREATE TRIGGER trg_Recebimento_INSERT BEFORE INSERT ON Recebimento
FOR EACH ROW
BEGIN
  DECLARE dia DATE;
  SELECT data_compra INTO dia FROM Compra WHERE id_compra=NEW.id_compra FOR UPDATE;
  IF @@session.transaction_isolation <> 'READ-COMMITTED' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Use SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=NEW.matricula_confirmacao AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Funcionario deve estar ativo';
  END IF;
  IF DATE(NEW.confirmado_em)<dia OR NOT EXISTS (SELECT 1 FROM Item_Compra WHERE id_compra=NEW.id_compra)
     OR EXISTS (SELECT 1 FROM Item_Compra i WHERE i.id_compra=NEW.id_compra AND i.qtd_comprada <>
       (SELECT COALESCE(SUM(d.qtd_recebida),0) FROM Distribuicao d WHERE d.id_compra=i.id_compra AND d.linha=i.linha))
     OR EXISTS (SELECT 1 FROM Distribuicao d JOIN Item_Compra i USING (id_compra,linha)
       JOIN Lote l USING (id_lote) WHERE d.id_compra=NEW.id_compra AND l.cod_produto<>i.cod_produto) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Compra incompleta, data inválida ou lote incompatível';
  END IF;
END//

-- Lotes

-- RN08: código e validade do lote não mudam (só 'bloqueado').
CREATE TRIGGER trg_Lote_UPDATE BEFORE UPDATE ON Lote
FOR EACH ROW
BEGIN
  IF NEW.cod_produto <> OLD.cod_produto OR NEW.codigo_fabricacao <> OLD.codigo_fabricacao OR NEW.validade <> OLD.validade THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Identificação e validade do lote são imutáveis';
  END IF;
END//

-- Vendas

-- RN18: vendedor ativo.
CREATE TRIGGER trg_Venda_INSERT BEFORE INSERT ON Venda
FOR EACH ROW
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=NEW.matricula_vendedor AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Funcionario deve estar ativo';
  END IF;
END//

-- RN23: venda paga não muda mais.
CREATE TRIGGER trg_Venda_UPDATE BEFORE UPDATE ON Venda
FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM Pagamento WHERE id_venda=OLD.id_venda LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=NEW.matricula_vendedor AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Funcionario deve estar ativo';
  END IF;
END//

-- RN23: itens de venda paga ficam congelados.
CREATE TRIGGER trg_Item_Venda_INSERT BEFORE INSERT ON Item_Venda
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_venda INTO travado FROM Venda WHERE id_venda=NEW.id_venda FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Pagamento WHERE id_venda=NEW.id_venda LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

CREATE TRIGGER trg_Item_Venda_UPDATE BEFORE UPDATE ON Item_Venda
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  IF NEW.id_venda <> OLD.id_venda THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A operação de origem é imutável';
  END IF;
  SELECT id_venda INTO travado FROM Venda WHERE id_venda=NEW.id_venda FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Pagamento WHERE id_venda=NEW.id_venda LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

CREATE TRIGGER trg_Item_Venda_DELETE BEFORE DELETE ON Item_Venda
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_venda INTO travado FROM Venda WHERE id_venda=OLD.id_venda FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Pagamento WHERE id_venda=OLD.id_venda LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

-- RN13: a receita entra junto com a venda e congela depois do pagamento.
CREATE TRIGGER trg_Receita_INSERT BEFORE INSERT ON Receita
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_venda INTO travado FROM Venda WHERE id_venda=NEW.id_venda FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Pagamento WHERE id_venda=NEW.id_venda LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

CREATE TRIGGER trg_Receita_UPDATE BEFORE UPDATE ON Receita
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  IF NEW.id_venda <> OLD.id_venda THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A operação de origem é imutável';
  END IF;
  SELECT id_venda INTO travado FROM Venda WHERE id_venda=OLD.id_venda FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Pagamento WHERE id_venda=OLD.id_venda LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

CREATE TRIGGER trg_Receita_DELETE BEFORE DELETE ON Receita
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_venda INTO travado FROM Venda WHERE id_venda=OLD.id_venda FOR UPDATE;
  IF EXISTS (SELECT 1 FROM Pagamento WHERE id_venda=OLD.id_venda LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operação já confirmada';
  END IF;
END//

-- RN10 a RN16: confere valor, validade, receita, bloqueio e saldo de cada lote.
-- RN13: produto com prescrição só sai com receita de até 30 dias e vendido por farmacêutico.
CREATE TRIGGER trg_Pagamento_INSERT BEFORE INSERT ON Pagamento
FOR EACH ROW
BEGIN
  DECLARE fim BOOLEAN DEFAULT FALSE;
  DECLARE lote_atual, vendedor INT;
  DECLARE demanda, disponivel BIGINT;
  DECLARE inicio DATETIME;
  DECLARE desconto, bruto DECIMAL(20,2);
  DECLARE liberado, controlado, receita_ok BOOLEAN;
  -- um registro por lote usado na venda
  DECLARE lotes CURSOR FOR SELECT id_lote,SUM(quantidade) FROM Item_Venda
    WHERE id_venda=NEW.id_venda GROUP BY id_lote ORDER BY id_lote;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET fim=TRUE;
  SELECT matricula_vendedor,data_hora,desconto_fixo INTO vendedor,inicio,desconto
    FROM Venda WHERE id_venda=NEW.id_venda FOR UPDATE;
  SELECT SUM(quantidade*preco_praticado) INTO bruto FROM Item_Venda WHERE id_venda=NEW.id_venda;
  IF @@session.transaction_isolation <> 'READ-COMMITTED' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Use SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED';
  END IF;
  IF bruto IS NULL OR NEW.valor_pago<>bruto-desconto OR NEW.concluida_em<inicio
    OR NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=vendedor AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Confira itens, vendedor, data, desconto e valor do pagamento';
  END IF;
  SET receita_ok = EXISTS (SELECT 1 FROM Receita WHERE id_venda=NEW.id_venda
        AND data_emissao BETWEEN DATE(NEW.concluida_em) - INTERVAL 30 DAY AND DATE(NEW.concluida_em))
    AND EXISTS (SELECT 1 FROM Funcionario WHERE matricula=vendedor AND cargo='Farmacêutico');
  OPEN lotes;
  conferir: LOOP
    FETCH lotes INTO lote_atual,demanda;
    IF fim THEN LEAVE conferir; END IF;
    SELECT l.bloqueado=0 AND l.validade>=DATE(NEW.concluida_em) AND p.ativo=1, p.exige_prescricao
      INTO liberado, controlado FROM Lote l JOIN Produto p USING (cod_produto)
      WHERE l.id_lote=lote_atual FOR UPDATE;
    SELECT saldo INTO disponivel FROM Saldo_Lote WHERE id_lote=lote_atual;
    IF liberado=0 OR demanda>disponivel THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lote indisponível ou saldo insuficiente';
    END IF;
    IF controlado=1 AND NOT receita_ok THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Produto exige receita de até 30 dias e venda por farmacêutico';
    END IF;
  END LOOP;
  CLOSE lotes;
END//

-- Pagamento é histórico: não altera nem apaga.
CREATE TRIGGER trg_Pagamento_UPDATE BEFORE UPDATE ON Pagamento
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento histórico imutável';
END//

CREATE TRIGGER trg_Pagamento_DELETE BEFORE DELETE ON Pagamento
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento histórico imutável';
END//

-- RN19: só cancela venda paga, com funcionário ativo.
CREATE TRIGGER trg_Cancelamento_INSERT BEFORE INSERT ON Cancelamento
FOR EACH ROW
BEGIN
  IF @@session.transaction_isolation <> 'READ-COMMITTED' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Use SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=NEW.matricula_responsavel AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Funcionario deve estar ativo';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM Pagamento WHERE id_venda=NEW.id_venda AND concluida_em<=NEW.cancelado_em LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Somente venda concluída pode ser cancelada';
  END IF;
END//

CREATE TRIGGER trg_Cancelamento_UPDATE BEFORE UPDATE ON Cancelamento
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento histórico imutável';
END//

CREATE TRIGGER trg_Cancelamento_DELETE BEFORE DELETE ON Cancelamento
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento histórico imutável';
END//

-- Ocorrências de estoque

-- RN22: perda ou ajuste negativo não pode deixar saldo negativo.
CREATE TRIGGER trg_Ocorrencia_Estoque_INSERT BEFORE INSERT ON Ocorrencia_Estoque
FOR EACH ROW
BEGIN
  DECLARE travado INT;
  SELECT id_lote INTO travado FROM Lote WHERE id_lote=NEW.id_lote FOR UPDATE;
  IF @@session.transaction_isolation <> 'READ-COMMITTED' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Use SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=NEW.matricula_responsavel AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Funcionario deve estar ativo';
  END IF;
  IF NEW.natureza<>'ajuste positivo' AND NEW.quantidade>(SELECT saldo FROM Saldo_Lote WHERE id_lote=NEW.id_lote) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A saída excede o saldo do lote';
  END IF;
END//

-- Ocorrência é histórico: corrigir = lançar outra.
CREATE TRIGGER trg_Ocorrencia_Estoque_UPDATE BEFORE UPDATE ON Ocorrencia_Estoque
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento histórico imutável';
END//

CREATE TRIGGER trg_Ocorrencia_Estoque_DELETE BEFORE DELETE ON Ocorrencia_Estoque
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento histórico imutável';
END//

-- Recebimento confirmado também é histórico.
CREATE TRIGGER trg_Recebimento_UPDATE BEFORE UPDATE ON Recebimento
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento histórico imutável';
END//

CREATE TRIGGER trg_Recebimento_DELETE BEFORE DELETE ON Recebimento
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento histórico imutável';
END//

DELIMITER ;
