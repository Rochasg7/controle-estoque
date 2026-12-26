-- ============================================================
-- DADOS DE TESTE - CONTROLE DE ESTOQUE
-- Ctrl+Enter roda só o comando onde está o cursor.
-- ============================================================


-- ============================================================
-- 1. CONSULTAS (uma de cada, use sempre estas)
-- ============================================================

SELECT * FROM setor;

SELECT * FROM usuario;

SELECT * FROM produto;

SELECT * FROM envio;

SELECT * FROM movimentacao;

-- Saldo do produto 1
SELECT SUM(quantidade) FROM movimentacao WHERE id_produto = 1;


-- ============================================================
-- 2. LANÇAMENTOS JÁ FEITOS (não rodar de novo neste banco)
-- Os números valem para um banco recém-criado.
-- ============================================================

-- Setores
INSERT INTO setor (nome) VALUES ('Almoxarifado');
INSERT INTO setor (nome) VALUES ('Producao');

-- Usuário
INSERT INTO usuario (id_setor, nome, login, senha_hash, perfil)
VALUES (1, 'Usuário Teste', 'teste', 'senha-falsa', 'ESTOQUISTA');

-- Produto
INSERT INTO produto (codigo, nome, unidade, tipo, estoque_minimo)
VALUES ('PAR-001', 'Parafuso sextavado M8', 'UN', 'MATERIAL_PRODUCAO', 100);

-- Entrada de 300 (saldo: 300)
INSERT INTO envio (id_usuario) VALUES (1);
INSERT INTO movimentacao (id_envio, id_produto, tipo, quantidade)
VALUES (1, 1, 'ENTRADA', 300);

-- Saída de 210 para a Produção (saldo: 90)
INSERT INTO envio (id_usuario) VALUES (1);
INSERT INTO movimentacao (id_envio, id_produto, id_setor_destino, tipo, quantidade)
VALUES (2, 1, 2, 'SAIDA', -210);

-- Devolução de 50 daquela saída (saldo: 140)
INSERT INTO envio (id_usuario) VALUES (1);
INSERT INTO movimentacao (id_envio, id_produto, id_saida_origem, tipo, quantidade)
VALUES (3, 1, 2, 'DEVOLUCAO', 50);
