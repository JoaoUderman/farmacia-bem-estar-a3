# Arquivo principal do app (streamlit run app/clientes.py).
# Tem a tela de Clientes, o menu com todas as páginas e o tratamento de erros do MySQL.
from datetime import date
import re

import mysql.connector
import streamlit as st
from cadastros import MODELOS, cadastros, estoque
from mysql.connector import errorcode
import operacoes
import relatorios

st.set_page_config(page_title="Farmácia Bem-Estar", layout="wide")

# Colunas editáveis da tabela Cliente.
CAMPOS = ("nome", "cpf", "nascimento", "telefone", "email", "endereco")


# Executa um comando na tabela Cliente. Com gravar=True (INSERT/UPDATE) faz o
# COMMIT e devolve quantas linhas mudaram; sem ele, devolve as linhas do SELECT.
def consultar(sql, parametros=(), *, gravar=False):
    with mysql.connector.connect(**dict(st.secrets["mysql"]), connection_timeout=5) as banco:
        with banco.cursor(dictionary=True) as cursor:
            cursor.execute(sql, parametros)
            if gravar:
                quantidade = cursor.rowcount
                banco.commit()
                return quantidade
            return cursor.fetchall()


# Troca o que a tela de clientes mostra (lista, edição ou inativação).
def selecionar(acao, cliente=None):
    if acao == "listar":
        st.session_state["reset_Clientes"] = True
    st.session_state.acao = acao
    st.session_state.original = cliente
    st.rerun()


# Volta para a lista mostrando uma mensagem de resultado.
def concluir(mensagem):
    st.session_state.aviso = mensagem
    selecionar("listar")


# Formulário de cliente: cadastro novo (INSERT) ou edição (UPDATE).
# Só o nome é obrigatório; CPF é opcional, mas único no banco.
def formulario(cliente):
    atual = cliente or {}
    with st.form(f"cliente_{atual.get('id_cliente', 'novo')}"):
        nome = st.text_input("Nome (obrigatório)", atual.get("nome") or "", max_chars=150)
        cpf = st.text_input("Número do Cadastro de Pessoas Físicas (opcional)", atual.get("cpf") or "", max_chars=14)
        nascimento = st.date_input("Data de nascimento", value=atual.get("nascimento"),
                                   min_value=date(1000, 1, 1), max_value=date.today(), format="DD/MM/YYYY")
        telefone = st.text_input("Telefone", atual.get("telefone") or "", max_chars=25)
        email = st.text_input("E-mail", atual.get("email") or "", max_chars=160)
        endereco = st.text_input("Endereço", atual.get("endereco") or "", max_chars=255)
        salvar = st.form_submit_button("Salvar", type="primary")
    if st.button("Voltar à lista"):
        selecionar("listar")
    if not salvar:
        return
    if not nome.strip():
        st.error("Informe o nome do cliente.")
        return
    cpf = cpf.strip()
    if cpf and not re.fullmatch(r"(?:[0-9]{11}|[0-9]{3}\.[0-9]{3}\.[0-9]{3}-[0-9]{2})", cpf):
        st.error("Informe os 11 dígitos do Cadastro de Pessoas Físicas, com ou sem pontuação.")
        return
    valores = (nome.strip(), re.sub(r"\D", "", cpf) or None, nascimento,
               telefone.strip() or None, email.strip() or None, endereco.strip() or None)
    if cliente is None:
        consultar("INSERT INTO Cliente (nome, cpf, nascimento, telefone, email, endereco, ativo) "
                  "VALUES (%s,%s,%s,%s,%s,%s,1)", valores, gravar=True)
    else:
        anteriores = tuple(cliente[c] for c in CAMPOS)
        if valores == anteriores:
            concluir("Nenhum campo foi alterado.")
        # O UPDATE só acontece se o cadastro ainda estiver igual a quando foi aberto.
        # Comparação binária preserva diferenças de caixa e acentos em edições simultâneas.
        alterados = consultar(
            "UPDATE Cliente SET nome=%s, cpf=%s, nascimento=%s, telefone=%s, email=%s, endereco=%s "
            "WHERE id_cliente=%s AND ativo=%s AND BINARY nome <=> %s AND cpf <=> %s "
            "AND nascimento <=> %s AND BINARY telefone <=> %s AND BINARY email <=> %s "
            "AND BINARY endereco <=> %s",
            (*valores, cliente["id_cliente"], cliente["ativo"], *anteriores), gravar=True)
        if not alterados:
            concluir("O cadastro mudou durante a edição. Abra-o novamente para revisar os dados.")
    concluir("Cliente atualizado." if cliente else "Cliente cadastrado.")


# Consulta de clientes com busca por nome ou CPF e filtro de situação (ativo/inativo).
def listar(tarefa):
    termo = st.text_input("Buscar por nome ou Cadastro de Pessoas Físicas").strip()
    situacao = st.radio("Situação", ["Ativos", "Inativos", "Todos"], horizontal=True)
    # Escapa os curingas para buscar o texto literal digitado.
    nome = termo.replace("!", "!!").replace("%", "!%").replace("_", "!_")
    cpf = re.sub(r"[.\s-]", "", termo)
    sql = ("SELECT id_cliente, nome, cpf, nascimento, telefone, email, endereco, ativo FROM Cliente "
           "WHERE (nome LIKE %s ESCAPE '!' OR (%s <> '' AND cpf LIKE %s))")
    parametros = [f"%{nome}%", cpf if cpf.isascii() and cpf.isdigit() else "", f"%{cpf}%"]
    if situacao != "Todos":
        sql += " AND ativo=%s"
        parametros.append(int(situacao == "Ativos"))
    clientes = consultar(sql + " ORDER BY nome, id_cliente", tuple(parametros))
    if not clientes:
        st.info("Nenhum cliente encontrado com esses filtros.")
        return
    st.dataframe([{"Código": c["id_cliente"], "Nome": c["nome"], "Cadastro de Pessoas Físicas": c["cpf"],
                   "Telefone": c["telefone"], "Situação": "Ativo" if c["ativo"] else "Inativo"}
                  for c in clientes], hide_index=True, width="stretch")
    por_id = {c["id_cliente"]: c for c in clientes}
    if tarefa == "Consultar":
        return
    codigo = st.selectbox("Selecionar cadastro para " + tarefa.lower(), list(por_id), index=None, placeholder="Escolha um cadastro",
                          format_func=lambda i: f"{por_id[i]['nome']} (#{i})")
    if codigo is not None:
        cliente = por_id[codigo]
        if tarefa == "Editar" and st.button("Abrir edição"):
            selecionar("editar", cliente)
        if tarefa == "Inativar" and cliente["ativo"] and st.button("Revisar inativação"):
            selecionar("inativar", cliente)


# Tela de Clientes: decide o que mostrar conforme a ação escolhida na barra.
def principal():
    if "aviso" in st.session_state:
        st.info(st.session_state.pop("aviso"))
    tarefa = barra("Clientes")
    acao = st.session_state.get("acao", "listar")
    if tarefa == "Cadastrar":
        formulario(None)
        return
    if acao == "listar":
        listar(tarefa)
    elif acao in ("novo", "editar"):
        st.subheader("Novo cliente" if acao == "novo" else "Editar cliente")
        formulario(st.session_state.original)
    elif acao == "inativar":
        cliente = st.session_state.original
        st.warning(f"Inativar {cliente['nome']} (#{cliente['id_cliente']})? O histórico será preservado.")
        if st.button("Confirmar inativação", type="primary"):
            # Exclusão lógica: o cliente não é apagado, só fica com ativo = 0.
            alterados = consultar("UPDATE Cliente SET ativo=0 WHERE id_cliente=%s AND ativo=1",
                                  (cliente["id_cliente"],), gravar=True)
            concluir("Cliente inativado." if alterados else "O cadastro já mudou. Confira a lista.")
        if st.button("Voltar"):
            selecionar("listar")


from interface import barra, cabecalho

# Páginas de operação e a função que desenha cada uma.
OPERACOES = {
    "Registrar compra": operacoes.compras, "Receber compra": operacoes.receber,
    "Corrigir compra pendente": operacoes.corrigir,
    "Registrar venda": operacoes.vendas, "Cancelar venda": operacoes.cancelar,
    "Perdas e ajustes": operacoes.ajustar, "Estoque por lote": estoque,
    "Relatórios": relatorios.pagina_relatorios,
}
# Grupos do menu lateral e da página inicial.
GRUPOS = {
    "Catálogo": ["Medicamentos e produtos", "Categorias", "Fabricantes"],
    "Pessoas e parceiros": ["Clientes", "Fornecedores", "Funcionários"],
    "Compras": ["Registrar compra", "Receber compra", "Corrigir compra pendente", "Histórico de compras"],
    "Vendas": ["Registrar venda", "Cancelar venda", "Histórico de vendas"],
    "Estoque": ["Estoque por lote", "Perdas e ajustes", "Movimentações por lote"],
    "Gestão": ["Relatórios"],
}

# Chama a tela certa pelo nome da página (cadastro, operação ou histórico).
def mostrar(nome):
    cabecalho(nome)
    if msg := st.session_state.pop("recibo", None):
        st.success(msg)
    if nome == "Clientes":
        principal()
    elif nome in MODELOS:
        cadastros(nome)
    elif nome in OPERACOES:
        OPERACOES[nome]()
    else:
        operacoes.historico(nome)

def criar_pagina(nome):
    return st.Page(lambda: mostrar(nome), title=nome, url_path="area_" + str(NOMES.index(nome)))

NOMES = [nome for grupo in GRUPOS.values() for nome in grupo]


ICONES = {
    "Catálogo": "medication",
    "Pessoas e parceiros": "groups",
    "Compras": "shopping_cart",
    "Vendas": "point_of_sale",
    "Estoque": "inventory_2",
    "Gestão": "bar_chart",
}


# Página inicial: um bloco verde por grupo, com atalhos para as telas.
def pagina_inicial():
    st.title("Página inicial")
    st.html("""<style>
    [class*="st-key-bloco_area_"] {
        background: #eaf5ee;
        border: 1px solid #bed9c9;
        border-radius: 16px;
        padding: 1.2rem 1.4rem;
        gap: .25rem;
    }
    .st-key-bloco_area_1, .st-key-bloco_area_3, .st-key-bloco_area_5 {
        background: #def0e7;
    }
    [class*="st-key-bloco_area_"] a:hover {
        background: #cce6d7;
    }
    </style>""")
    grupos = list(GRUPOS.items())
    for linha in range(0, len(grupos), 3):
        colunas = st.columns(3)
        for indice, (grupo, nomes) in enumerate(grupos[linha:linha + 3]):
            with colunas[indice].container(key=f"bloco_area_{linha + indice}"):
                st.subheader(f":material/{ICONES[grupo]}: {grupo}", anchor=False)
                for nome in nomes:
                    st.page_link(paginas[nome], label=nome, width="stretch")


# A interface já está em português. Preserve os rótulos também nos navegadores
# que oferecem tradução automática para páginas identificadas como inglesas.
st.html("""<script>
document.documentElement.lang = "pt-BR";
document.documentElement.setAttribute("translate", "no");
document.documentElement.classList.add("notranslate");
</script>""", unsafe_allow_javascript=True)

# Monta o menu lateral e roda a página escolhida.
paginas = {nome: criar_pagina(nome) for nome in NOMES}
inicio = st.Page(pagina_inicial, title="Página inicial", default=True)
menu = {"": [inicio], **{grupo: [paginas[nome] for nome in nomes] for grupo, nomes in GRUPOS.items()}}
try:
    atual = st.navigation(menu, position="hidden")
    with st.sidebar:
        st.page_link(inicio, label="**Página inicial**", icon=":material/home:", width="stretch")
        for grupo, nomes in GRUPOS.items():
            st.subheader(grupo, anchor=False)
            for nome in nomes:
                st.page_link(paginas[nome], label=f"**{nome}**" if atual.title == nome else nome,
                             width="stretch")
    atual.run()
# Erros de qualquer tela chegam aqui e viram mensagem amigável.
except ValueError as erro:
    st.error(str(erro))
except (FileNotFoundError, KeyError):
    st.error("Configure a seção [mysql] em .streamlit/secrets.toml conforme as instruções de configuração do projeto.")
except mysql.connector.Error as erro:
    if erro.errno == errorcode.ER_DUP_ENTRY:
        st.error("Valor duplicado. Confira Cadastro de Pessoas Físicas, Cadastro Nacional da Pessoa Jurídica, código de barras ou contato e consulte também os inativos.")
    elif erro.errno == errorcode.ER_ACCESS_DENIED_ERROR:
        st.error("O MySQL recusou o acesso. Confira o usuário e a senha na configuração local.")
    # 45000 = erro lançado por um trigger (SIGNAL); mostra a mensagem da regra.
    elif erro.sqlstate == "45000":
        st.error(erro.msg)
    else:
        st.error(f"Não foi possível concluir a operação no MySQL (código {erro.errno}). Confira a máquina virtual e a conexão.")
