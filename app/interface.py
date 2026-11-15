import streamlit as st

DESCRICOES = {
    "Medicamentos e produtos": "Preços de venda, classificação de prescrição e limites de reposição.",
    "Categorias": "Grupos usados para organizar e filtrar o catálogo.",
    "Fabricantes": "Empresas responsáveis pela fabricação dos produtos.",
    "Clientes": "Identificação, dados de contato e situação cadastral.",
    "Fornecedores": "Dados comerciais e canais de contato das empresas fornecedoras.",
    "Funcionários": "Matrícula, cargo e identificação dos responsáveis pelas operações.",
    "Registrar compra": "Informe o fornecedor, os produtos, as quantidades e os custos da compra.",
    "Receber compra": "Confira os itens recebidos e distribua as unidades entre os lotes.",
    "Corrigir compra pendente": "Altere quantidades e custos ou exclua uma compra antes do recebimento.",
    "Histórico de compras": "Consulte as compras por período, fornecedor, produto e situação.",
    "Registrar venda": "Selecione os produtos por lote e registre o pagamento.",
    "Cancelar venda": "Informe o motivo do cancelamento para devolver os itens ao estoque.",
    "Histórico de vendas": "Consulte as vendas por período, cliente, produto e situação.",
    "Perdas e ajustes": "Registre perdas ou corrija o saldo de um lote.",
    "Relatórios": "Acompanhe vendas, reposição de produtos, vencimentos, clientes e fornecedores.",
    "Movimentações por lote": "Rastreie cada entrada, saída e estorno pelo número da operação de origem.",
    "Estoque por lote": "Consulte o saldo físico, as unidades disponíveis e as validades dos lotes.",
}


def cabecalho(nome):
    st.title(nome)
    if nome in DESCRICOES:
        st.caption(DESCRICOES[nome])


def barra(tabela):
    chave = "tarefa_" + tabela
    def limpar():
        st.session_state.pop("cadastro_" + tabela, None)
        if tabela == "Clientes":
            st.session_state.pop("acao", None)
            st.session_state.pop("original", None)
    if st.session_state.pop("reset_" + tabela, False):
        st.session_state[chave] = "Consultar"
        limpar()
    return st.segmented_control("Ações do cadastro", ["Consultar", "Cadastrar", "Editar", "Inativar"],
                                default="Consultar", key=chave, on_change=limpar, width="stretch") or "Consultar"
