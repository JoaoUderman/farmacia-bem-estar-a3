# Farmácia Bem-Estar — Projeto A3

Projeto acadêmico de banco de dados para uma farmácia. O modelo acompanha compras, recebimentos por lote, vendas e cancelamentos.

**Relatório técnico completo:** [docs/Relatorio_Tecnico_Farmacia_Bem_Estar_Revisado.pdf](docs/Relatorio_Tecnico_Farmacia_Bem_Estar_Revisado.pdf)

**Evidência complementar da venda com receita (RN13):** [docs/Evidencia_Complementar_Venda_com_Receita.pdf](docs/Evidencia_Complementar_Venda_com_Receita.pdf). Venda #20 concluída pela tela, conferida no banco (receita e pagamento), e a recusa do trigger quando falta a receita.

| Pasta | Conteúdo |
| --- | --- |
| [docs](docs/) | Relatório técnico (PDF), levantamento inicial, escopo, requisitos, minimundo e modelagem completa. |
| [diagramas](diagramas/) | Diagrama editável corrigido e PDF disponível para consulta. |
| [sql](sql/) | Scripts do banco em três arquivos: estrutura (DDL), dados (DML) e consultas (DQL). |
| [evidencias](evidencias/) | Capturas das telas do sistema com os dados de exemplo e do Workbench com o saldo após uma venda. Os arquivos 16 a 18 e os .txt mostram a venda com receita concluída e conferida no banco. |
| [app](app/) | Aplicação Streamlit: cadastros, compras, recebimento por lote, vendas, cancelamento, perdas e ajustes, estoque, históricos e relatórios. |

## Executar a aplicação no Windows

Com a VM ligada e a tabela `Cliente` já criada, abra a raiz deste repositório no terminal do VS Code. Use o ambiente virtual Python 3.14 do projeto. Se você já ativou a `.venv` da pasta Programa, ela também funciona aqui.

```powershell
python -m pip install -r app/requirements.txt
Copy-Item .streamlit/secrets.example.toml .streamlit/secrets.toml
```

Faça a cópia somente na primeira configuração. Edite o arquivo local `.streamlit/secrets.toml` com o acesso à sua VM. O Git ignora esse arquivo. A conta precisa de SELECT, INSERT e UPDATE na tabela Cliente.

```powershell
python -m streamlit run app/clientes.py
```

Abra o endereço local indicado no terminal. Para testar, cadastre um cliente fictício, pesquise pelo nome, edite o telefone e confirme a inativação. Selecione **Inativos** para conferir que o histórico foi preservado. O CPF é opcional e, quando preenchido, deve ser único.

No menu lateral, cadastre uma categoria e um fabricante antes do primeiro medicamento. Em **Medicamentos e produtos**, informe o preço, estoque mínimo e se exige prescrição. A validade e a quantidade física aparecem em **Estoque por lote**. O recebimento confirmado é que dá entrada no saldo.

Para os demais cadastros, a conta também precisa de SELECT, INSERT e UPDATE nas tabelas correspondentes, além de DELETE em Contato_Fornecedor para editar os contatos e acesso de leitura às visões de estoque.

## Criar o banco

No MySQL Workbench, conectado à sua VM, execute **cada arquivo inteiro, nesta ordem**:

| Ordem | Arquivo | O que faz |
| --- | --- | --- |
| 1 | [sql/01_ddl.sql](sql/01_ddl.sql) | Cria o banco `farmacia_a3`, as 18 tabelas (PK, FK, UNIQUE, NOT NULL, CHECK), índices, 3 views e 29 triggers. **Apaga e recria tudo.** |
| 2 | [sql/02_dml.sql](sql/02_dml.sql) | Dados fictícios relativos à data de hoje: vendas dos últimos 60 dias (duas com receita), um lote vencido, uma compra pendente, uma venda cancelada, exemplos de UPDATE e DELETE. |
| 3 | [sql/03_dql.sql](sql/03_dql.sql) | 16 consultas de gestão comentadas (JOIN, GROUP BY, COUNT, AVG, HAVING, filtros de data). Rode uma por vez com Ctrl+Enter. |

Rodar 01 e 02 de novo "reseta" o banco para a demonstração. Os triggers exigem `SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED` (os scripts e o app já fazem isso).

## Navegação da versão 1.0

O menu lateral separa catálogo, pessoas e parceiros, compras, vendas e estoque. Cada cadastro tem uma página própria com as ações Consultar, Cadastrar, Editar e Inativar.

- **Compras** — registre os itens e custos, abra o recebimento pendente e distribua cada quantidade pelos lotes antes de confirmar.
- **Vendas** — escolha os lotes, confira o total com desconto e registre o pagamento. O cancelamento integral exige responsável e justificativa.
- **Venda com receita** — produto que exige prescrição pede médico, CRM/UF, paciente e data da receita (até 30 dias). Só farmacêutico pode concluir; o trigger do pagamento confere de novo.
- **Estoque** — consulte saldos, vencimentos em até 30 dias, perdas, ajustes e movimentos por lote.
- **Relatórios** — estoque baixo, vencimentos, faturamento por categoria, ticket médio por vendedor, mais vendidos, canceladas, compras por fornecedor e clientes sem compra; cada aba mostra o SQL usado.
- **Históricos** — filtre compras e vendas por período, produto, situação e fornecedor ou cliente. O total vendido considera as vendas concluídas selecionadas.

Para as operações, configure uma conta com acesso às tabelas e visões do projeto, incluindo leitura dos cadastros e eventos, inserção das operações e permissão para reutilizar lotes no recebimento. Execute o esquema MySQL da pasta sql antes do primeiro uso.
