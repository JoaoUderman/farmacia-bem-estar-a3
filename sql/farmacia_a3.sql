-- Etapa 2.2 da A3 | Farmácia Bem-Estar | MySQL 8.4 (InnoDB)
-- Execute o arquivo inteiro em uma conexão, em um servidor de testes.
-- Interrompa a execução ao primeiro erro.
-- Execute em farmacia_a3 vazio.
USE farmacia_a3;
SET NAMES utf8mb4;
SET default_storage_engine = InnoDB;
SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;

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

CREATE TABLE Fornecedor (
  id_fornecedor INT NOT NULL AUTO_INCREMENT,
  cnpj CHAR(14) NOT NULL,
  razao_social VARCHAR(150) NOT NULL,
  endereco VARCHAR(255) NOT NULL,
  ativo BOOLEAN NOT NULL CHECK (ativo IN (0,1)),
  PRIMARY KEY (id_fornecedor),
  UNIQUE (cnpj)
);

CREATE TABLE Contato_Fornecedor (
  id_fornecedor INT NOT NULL,
  tipo VARCHAR(20) NOT NULL,
  valor VARCHAR(160) NOT NULL,
  PRIMARY KEY (id_fornecedor, tipo, valor),
  FOREIGN KEY (id_fornecedor) REFERENCES Fornecedor (id_fornecedor)
);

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
  UNIQUE (cpf)
);

CREATE TABLE Compra (
  id_compra INT NOT NULL AUTO_INCREMENT,
  id_fornecedor INT NOT NULL,
  matricula_registro INT NOT NULL,
  data_compra DATE NOT NULL,
  PRIMARY KEY (id_compra),
  FOREIGN KEY (id_fornecedor) REFERENCES Fornecedor (id_fornecedor),
  FOREIGN KEY (matricula_registro) REFERENCES Funcionario (matricula)
);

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

CREATE TABLE Recebimento (
  id_compra INT NOT NULL,
  confirmado_em DATETIME NOT NULL,
  matricula_confirmacao INT NOT NULL,
  PRIMARY KEY (id_compra),
  FOREIGN KEY (id_compra) REFERENCES Compra (id_compra),
  FOREIGN KEY (matricula_confirmacao) REFERENCES Funcionario (matricula)
);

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

CREATE TABLE Pagamento (
  id_venda INT NOT NULL,
  concluida_em DATETIME NOT NULL,
  meio VARCHAR(15) NOT NULL,
  valor_pago DECIMAL(12,2) NOT NULL,
  PRIMARY KEY (id_venda),
  FOREIGN KEY (id_venda) REFERENCES Venda (id_venda),
  CHECK (meio IN ('dinheiro','pix','debito','credito') AND valor_pago >= 0)
);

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

ALTER TABLE Lote ADD INDEX ix_lote_validade (validade);
CREATE INDEX ix_venda_data ON Venda (data_hora);
CREATE INDEX ix_compra_data ON Compra (data_compra);

-- O saldo é derivado de eventos confirmados. Um estorno preserva a saída original.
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

CREATE VIEW Saldo_Lote AS
SELECT l.id_lote, l.cod_produto, l.validade, COALESCE(SUM(m.variacao),0) AS saldo
FROM Lote l LEFT JOIN Movimentacao_Estoque m USING (id_lote)
GROUP BY l.id_lote, l.cod_produto, l.validade;

DELIMITER //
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

CREATE TRIGGER trg_Venda_INSERT BEFORE INSERT ON Venda
FOR EACH ROW
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Funcionario WHERE matricula=NEW.matricula_vendedor AND ativo=1 LOCK IN SHARE MODE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Funcionario deve estar ativo';
  END IF;
END//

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

CREATE TRIGGER trg_Lote_UPDATE BEFORE UPDATE ON Lote
FOR EACH ROW
BEGIN
  IF NEW.cod_produto <> OLD.cod_produto OR NEW.codigo_fabricacao <> OLD.codigo_fabricacao OR NEW.validade <> OLD.validade THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Identificação e validade do lote são imutáveis';
  END IF;
END//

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

CREATE TRIGGER trg_Pagamento_INSERT BEFORE INSERT ON Pagamento
FOR EACH ROW
BEGIN
  DECLARE fim BOOLEAN DEFAULT FALSE;
  DECLARE lote_atual, vendedor INT;
  DECLARE demanda, disponivel BIGINT;
  DECLARE inicio DATETIME;
  DECLARE desconto, bruto DECIMAL(20,2);
  DECLARE liberado BOOLEAN;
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
  OPEN lotes;
  conferir: LOOP
    FETCH lotes INTO lote_atual,demanda;
    IF fim THEN LEAVE conferir; END IF;
    SELECT l.bloqueado=0 AND l.validade>=DATE(NEW.concluida_em) AND p.ativo=1 AND p.exige_prescricao=0
      INTO liberado FROM Lote l JOIN Produto p USING (cod_produto)
      WHERE l.id_lote=lote_atual FOR UPDATE;
    SELECT saldo INTO disponivel FROM Saldo_Lote WHERE id_lote=lote_atual;
  IF liberado=0 OR demanda>disponivel THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lote indisponível ou saldo insuficiente';
  END IF;
  END LOOP;
  CLOSE lotes;
END//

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

DELIMITER ;

-- Massa fictícia. Datas relativas mantêm o exemplo de validade reproduzível.
START TRANSACTION;
INSERT INTO Categoria VALUES (1,'Materiais de curativo',1);
INSERT INTO Fabricante VALUES (1,'Fábrica Escola',1);
INSERT INTO Produto VALUES (1,1,1,NULL,'Gaze','Pacote de gaze',6.00,5,0,1);
INSERT INTO Fornecedor VALUES (1,'00000000000001','Distribuidora Exemplo','Rua Escola, 10',1);
INSERT INTO Contato_Fornecedor VALUES (1,'email','compras@example.invalid');
INSERT INTO Funcionario VALUES (1,'Ana Exemplo','00000000001','Atendente',CURRENT_DATE,1);
INSERT INTO Cliente VALUES (1,'Cliente Exemplo',NULL,NULL,NULL,NULL,NULL,1);
INSERT INTO Lote VALUES (1,1,'A',NULL,CURRENT_DATE + INTERVAL 20 DAY,0),
                        (2,1,'B',NULL,CURRENT_DATE + INTERVAL 90 DAY,0);
INSERT INTO Compra VALUES (10,1,1,CURRENT_DATE),(11,1,1,CURRENT_DATE);
INSERT INTO Item_Compra VALUES (10,1,1,10,4.00),(11,1,1,2,4.50);
INSERT INTO Distribuicao VALUES (10,1,1,6),(10,1,2,4),(11,1,1,2);
INSERT INTO Recebimento VALUES (10,NOW(),1),(11,NOW(),1);
COMMIT;

START TRANSACTION;
INSERT INTO Venda VALUES (1,NOW(),1,NULL,2.00);
INSERT INTO Item_Venda VALUES (1,1,1,3,6.00),(1,2,2,1,6.00);
INSERT INTO Pagamento VALUES (1,NOW(),'pix',22.00);
COMMIT;
-- Esperado após a venda: A = 5; B = 3.
SELECT id_lote,saldo FROM Saldo_Lote ORDER BY id_lote;
INSERT INTO Cancelamento VALUES (1,NOW(),1,'Cancelamento integral solicitado pelo comprador');
-- Esperado após o estorno: A = 8; B = 4.
SELECT id_lote,saldo FROM Saldo_Lote ORDER BY id_lote;

-- UPDATE de cadastro e DELETE controlado de contato provisório.
UPDATE Produto SET descricao='Pacote de gaze para curativo' WHERE cod_produto=1;
START TRANSACTION;
INSERT INTO Contato_Fornecedor VALUES (1,'telefone','0000-0000');
DELETE FROM Contato_Fornecedor WHERE id_fornecedor=1 AND tipo='telefone' AND valor='0000-0000';
COMMIT;

-- Estoque físico e quantidade liberada para venda por lote.
SELECT p.nome,l.codigo_fabricacao,s.validade,s.saldo,
       IF(p.ativo AND NOT p.exige_prescricao AND NOT l.bloqueado AND s.validade>=CURRENT_DATE,s.saldo,0) AS disponivel
FROM Saldo_Lote s JOIN Lote l USING (id_lote) JOIN Produto p ON p.cod_produto=l.cod_produto
ORDER BY p.nome,s.validade;

-- Lotes com saldo que vencem nos próximos 30 dias, incluindo hoje.
SELECT l.codigo_fabricacao,p.nome,s.validade,s.saldo FROM Saldo_Lote s
JOIN Lote l USING (id_lote) JOIN Produto p ON p.cod_produto=l.cod_produto
WHERE s.saldo>0 AND s.validade BETWEEN CURRENT_DATE AND CURRENT_DATE + INTERVAL 30 DAY
ORDER BY s.validade;

-- Vendas que utilizaram o lote A, preservando o histórico de cancelamento.
SELECT v.id_venda,v.data_hora,c.nome AS cliente,i.quantidade,i.preco_praticado,
       IF(x.id_venda IS NULL,'concluída','cancelada') AS situacao
FROM Item_Venda i JOIN Venda v USING (id_venda) JOIN Pagamento pg USING (id_venda)
LEFT JOIN Cliente c ON c.id_cliente=v.id_cliente LEFT JOIN Cancelamento x USING (id_venda)
WHERE i.id_lote=1 ORDER BY v.data_hora,v.id_venda,i.linha;

-- Volume de compras e custo médio ponderado por fornecedor no mês atual.
SELECT f.razao_social,COUNT(DISTINCT c.id_compra) AS compras,SUM(i.qtd_comprada) AS unidades,
       ROUND(SUM(i.qtd_comprada*i.custo_unitario)/SUM(i.qtd_comprada),2) AS custo_medio_unitario
FROM Compra c JOIN Fornecedor f USING (id_fornecedor) JOIN Item_Compra i USING (id_compra)
WHERE c.data_compra >= CURRENT_DATE - INTERVAL (DAYOFMONTH(CURRENT_DATE)-1) DAY
  AND c.data_compra <= CURRENT_DATE GROUP BY f.id_fornecedor,f.razao_social;

-- Histórico de cada entrada, saída, perda, ajuste e estorno.
SELECT * FROM Movimentacao_Estoque ORDER BY id_lote,data_hora,origem,linha,natureza;

