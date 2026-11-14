# Farmácia Bem-Estar — Projeto A3

Projeto acadêmico de banco de dados para uma farmácia. O modelo acompanha compras, recebimentos por lote, vendas e cancelamentos.

| Pasta | Conteúdo |
| --- | --- |
| [docs](docs/) | Levantamento inicial, escopo, requisitos, minimundo e modelagem completa. |
| [diagramas](diagramas/) | Diagrama editável corrigido e PDF disponível para consulta. |
| [sql](sql/) | Script da etapa 2.2 para MySQL 8.4, com estrutura, regras, dados fictícios e consultas. |
| [evidencias](evidencias/) | Captura do MySQL Workbench com o saldo após a venda de exemplo. |
| [app](app/) | Clientes, medicamentos e produtos, categorias, fabricantes, fornecedores com contatos, funcionários e consulta de estoque por lote. |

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

## Executar o exemplo

1. Conecte o MySQL Workbench à sua instância MySQL 8.4.
2. Prepare um banco **vazio** chamado `farmacia_a3`. Se ele já contiver tabelas, utilize outra instância de testes.
3. Abra [farmacia_a3.sql](sql/farmacia_a3.sql) e execute o arquivo inteiro uma vez, na mesma conexão. Em caso de erro, confira a primeira mensagem em **Output** antes de tentar novamente.
4. Compare os resultados das duas consultas de saldo com os valores esperados abaixo.

| Momento | Lote 1 | Lote 2 |
| --- | ---: | ---: |
| Após a venda | 5 | 3 |
| Após o cancelamento integral | 8 | 4 |

A [captura do Workbench](evidencias/saldo-apos-venda.png) registra a primeira conferência. A conexão deve ser configurada por cada integrante conforme a sua VM.

## Navegação da versão 1.0

O menu lateral separa catálogo, pessoas e parceiros, compras, vendas e estoque. Cada cadastro tem uma página própria com as ações Consultar, Cadastrar, Editar e Inativar.

- **Compras** — registre os itens e custos, abra o recebimento pendente e distribua cada quantidade pelos lotes antes de confirmar.
- **Vendas** — escolha os lotes, confira o total com desconto e registre o pagamento. O cancelamento integral exige responsável e justificativa.
- **Estoque** — consulte saldos, vencimentos em até 30 dias, perdas, ajustes e movimentos por lote.
- **Históricos** — filtre compras e vendas por período, produto, situação e fornecedor ou cliente. O total vendido considera as vendas concluídas selecionadas.

Para as operações, configure uma conta com acesso às tabelas e visões do projeto, incluindo leitura dos cadastros e eventos, inserção das operações e permissão para reutilizar lotes no recebimento. Execute o esquema MySQL da pasta sql antes do primeiro uso.
