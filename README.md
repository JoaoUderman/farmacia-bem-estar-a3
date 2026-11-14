# Farmácia Bem-Estar — Projeto A3

Projeto acadêmico de banco de dados para uma farmácia. O modelo acompanha compras, recebimentos por lote, vendas e cancelamentos.

| Pasta | Conteúdo |
| --- | --- |
| [docs](docs/) | Levantamento inicial, escopo, requisitos, minimundo e modelagem completa. |
| [diagramas](diagramas/) | Diagrama editável corrigido e PDF disponível para consulta. |
| [sql](sql/) | Script da etapa 2.2 para MySQL 8.4, com estrutura, regras, dados fictícios e consultas. |
| [evidencias](evidencias/) | Captura do MySQL Workbench com o saldo após a venda de exemplo. |
| [app](app/) | Pasta reservada para a interface da próxima etapa. |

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
