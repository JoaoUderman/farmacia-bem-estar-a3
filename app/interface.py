# Peças de tela usadas por todas as páginas: título, barra de ações e campo numérico.
import streamlit as st

# Texto curto que aparece embaixo do título de cada página.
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


# Título da página com a descrição.
def cabecalho(nome):
    st.title(nome)
    if nome in DESCRICOES:
        st.caption(DESCRICOES[nome])


# Barra com as ações do CRUD (Consultar, Cadastrar, Editar, Inativar).
# Ao trocar de ação, limpa o formulário que estava aberto.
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

# Maiores valores aceitos pelos tipos INT e DECIMAL(12,2) do banco.
MAX_INTEIRO = 2147483647
MAX_DINHEIRO = 9999999999.99


# Campo numérico com um seletor de incremento ao lado (1, 5, 10... ou 0,01, 0,10...).
# Inteiro quando o mínimo é int; dinheiro com duas casas quando é float.
def numero_com_passo(rotulo, chave, minimo, maximo=None, *, value=None, disabled=False):
    inteiro = isinstance(minimo, int)
    passos = [1, 5, 10, 50, 100] if inteiro else [0.01, 0.10, 0.50, 1.00, 5.00]
    if maximo is None:
        maximo = MAX_INTEIRO if inteiro else MAX_DINHEIRO
    inicial = min(maximo, max(minimo, minimo if value is None else value))
    # Um recebimento ou uma venda concorrente pode reduzir o limite entre duas interações.
    anterior = st.session_state.get(chave, inicial)
    st.session_state[chave] = min(maximo, max(minimo, inicial if anterior is None else anterior))
    with st.container(horizontal=True, wrap=False, vertical_alignment="bottom", gap="xsmall"):
        campo = st.empty()
        passo = st.selectbox(f"Incremento de {rotulo}", passos, index=0 if inteiro else 3,
                             key=f"passo_{chave}", label_visibility="collapsed", width=90,
                             format_func=str if inteiro else lambda v: f"{v:.2f}".replace(".", ","),
                             disabled=disabled)
        return campo.number_input(rotulo, min_value=minimo, max_value=maximo,
                                  step=passo, format="%d" if inteiro else "%.2f", key=chave,
                                  disabled=disabled)
