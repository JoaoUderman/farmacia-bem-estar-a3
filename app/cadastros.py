# Cadastros do catálogo (produto, categoria, fabricante), fornecedores e funcionários,
# a tela de estoque e as funções de acesso ao banco usadas pelo resto do app.
from contextlib import contextmanager
from datetime import date
from decimal import Decimal
import re

import mysql.connector
import streamlit as st
from interface import barra, numero_com_passo

# Os nomes usados na montagem do SQL vêm exclusivamente deste catálogo.
# Cada tela: (tabela, chave primária, coluna exibida, {coluna: rótulo do formulário}).
MODELOS = {
    "Categorias": ("Categoria", "id_categoria", "nome", {"nome": "Nome"}),
    "Fabricantes": ("Fabricante", "id_fabricante", "nome", {"nome": "Nome"}),
    "Medicamentos e produtos": ("Produto", "cod_produto", "nome", {
        "nome": "Nome", "descricao": "Descrição", "codigo_barras": "Código de barras (opcional)",
        "id_categoria": "Categoria", "id_fabricante": "Fabricante", "preco_atual": "Preço de venda (R$)",
        "estoque_minimo": "Estoque mínimo", "exige_prescricao": "Exige prescrição"}),
    "Fornecedores": ("Fornecedor", "id_fornecedor", "razao_social", {
        "razao_social": "Razão social", "cnpj": "Cadastro Nacional da Pessoa Jurídica", "endereco": "Endereço"}),
    "Funcionários": ("Funcionario", "matricula", "nome", {
        "nome": "Nome", "cpf": "Cadastro de Pessoas Físicas", "cargo": "Cargo", "data_admissao": "Data de admissão"}),
}
# Campos que são chave estrangeira e a tabela de onde vêm as opções.
REFERENCIAS = {"id_categoria": "Categoria", "id_fabricante": "Fabricante"}
# Tamanho máximo de cada campo de texto, igual ao VARCHAR do banco.
LIMITES = {"nome": 150, "razao_social": 150, "descricao": 255, "codigo_barras": 40,
           "cargo": 80, "endereco": 255, "cpf": 14, "cnpj": 18}


# Abre a conexão com o MySQL (dados em .streamlit/secrets.toml) e entrega um cursor.
# Tudo o que for executado dentro do "with" é uma transação só: o COMMIT acontece
# no final; se der erro no meio, a conexão fecha sem COMMIT e nada é gravado.
@contextmanager
def cursor_banco():
    with mysql.connector.connect(**dict(st.secrets["mysql"]), connection_timeout=5) as banco:

        with banco.cursor(dictionary=True) as cursor:
            # Os triggers de estoque exigem esse nível de isolamento.
            cursor.execute("SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED")
            yield cursor
            banco.commit()


# Executa um SELECT e devolve as linhas como lista de dicionários.
# Os valores vão sempre como parâmetros (%s), nunca colados no texto do SQL.
def ler(sql, parametros=()):
    with cursor_banco() as cursor:
        cursor.execute(sql, parametros)
        return cursor.fetchall()


# Opções de uma chave estrangeira (ex.: todas as categorias) para o selectbox.
def referencias(campo):
    tabela = REFERENCIAS[campo]
    return {r[campo]: r for r in ler(f"SELECT {campo}, nome, ativo FROM {tabela} ORDER BY nome")}


# Tela "Estoque por lote". O saldo vem da view Saldo_Lote (soma das movimentações).
# Disponível = saldo de lote que pode ser vendido (produto ativo, lote não
# bloqueado e dentro da validade). Produto com prescrição conta, mas só sai com receita.
def estoque():
    filtro = st.segmented_control("Exibir lotes", ["Todos", "Validade próxima", "Estoque mínimo"], default="Todos")
    termo = st.text_input("Nome do produto ou código de fabricação")
    linhas = ler("""
        SELECT p.nome AS Produto, l.codigo_fabricacao AS Lote, l.validade AS Validade,
               s.saldo AS Físico, p.cod_produto AS Código, p.estoque_minimo AS Mínimo,
               (l.validade BETWEEN CURRENT_DATE AND CURRENT_DATE + INTERVAL 30 DAY) AS `Vence em até 30 dias`,
               IF(p.ativo AND NOT l.bloqueado AND l.validade >= CURRENT_DATE,
                  s.saldo, 0) AS Disponível
        FROM Saldo_Lote s JOIN Lote l ON l.id_lote=s.id_lote
        JOIN Produto p ON p.cod_produto=l.cod_produto
        WHERE 1=1
        ORDER BY p.nome,l.validade,l.id_lote
    """)
    # Soma o disponível de todos os lotes do produto para comparar com o estoque mínimo.
    totais = {}
    for r in linhas:
        totais[r["Código"]] = totais.get(r["Código"], 0) + r["Disponível"]
    for r in linhas:
        r["Estoque mínimo atingido"] = totais[r["Código"]] <= r["Mínimo"]
    linhas = [r for r in linhas if (termo.casefold() in r["Produto"].casefold() or termo.casefold() in r["Lote"].casefold()) and (filtro != "Validade próxima" or r["Vence em até 30 dias"]) and (filtro != "Estoque mínimo" or r["Estoque mínimo atingido"])]
    if linhas:
        st.dataframe(linhas, hide_index=True, width="stretch")
    else:
        st.info("Nenhum lote encontrado.")


# Contatos de um fornecedor (atributo multivalorado: tabela Contato_Fornecedor).
def contatos_fornecedor(codigo):
    return ler("SELECT tipo, valor FROM Contato_Fornecedor WHERE id_fornecedor=%s ORDER BY tipo,valor",
               (codigo,))


# Converte o texto digitado ("telefone: 71 9999-0000", um por linha) em pares (tipo, valor).
def ler_contatos(texto):
    contatos = []
    for linha in texto.splitlines():
        if not linha.strip():
            continue
        tipo, separador, valor = linha.partition(":")
        tipo, valor = tipo.strip(), valor.strip()
        if not separador or not tipo or not valor or len(tipo)>20 or len(valor)>160:
            raise ValueError("Use um contato por linha, no formato telefone: número ou email: endereço.")
        contatos.append((tipo, valor))
    return contatos


# Desenha o campo certo para cada coluna: lista para chave estrangeira e cargo,
# caixa de marcar para prescrição, número para preço/estoque e texto para o resto.
def campo_formulario(campo, rotulo, atual, opcoes, registro):
    if campo in REFERENCIAS:
        registros = opcoes[campo]
        ids = [i for i,r in registros.items() if r["ativo"] or i == atual]
        return st.selectbox(rotulo, ids, index=ids.index(atual) if atual in ids else None,
                            placeholder="Escolha uma opção", format_func=lambda i: registros[i]["nome"] + f" (#{i})")
    if campo == "cargo":
        # Mesmos valores do CHECK ck_funcionario_cargo da tabela Funcionario.
        cargos = ["Atendente", "Operador de caixa", "Gerente", "Farmacêutico"]
        return st.selectbox(rotulo, cargos, placeholder="Escolha um cargo", index=cargos.index(atual) if atual in cargos else None)
    if campo == "exige_prescricao":
        return int(st.checkbox(rotulo, value=bool(atual)))
    if campo == "estoque_minimo":
        return numero_com_passo(rotulo, f"minimo_{registro}", 0, value=atual or 0)
    if campo == "preco_atual":
        return str(numero_com_passo(rotulo, f"preco_{registro}", 0.0, value=float(atual or 0)))
    if campo == "data_admissao":
        return st.date_input(rotulo, value=atual or date.today(), min_value=date(1900,1,1),
                             max_value=date.today(), format="DD/MM/YYYY")
    return st.text_input(rotulo, "" if atual is None else str(atual),
                         max_chars=LIMITES.get(campo, 16)).strip()


# Confere os dados antes de ir ao banco: campos obrigatórios, CPF/CNPJ só com
# dígitos e preço com até duas casas. Código de barras vazio vira NULL.
def validar(dados):
    for chave in dados:
        valor = dados[chave]
        if chave == "codigo_barras" and not valor:
            dados[chave] = None
        elif valor is None or valor == "":
            raise ValueError("Preencha os campos obrigatórios e selecione os cadastros vinculados.")
        elif chave in ("cpf", "cnpj"):
            numero = re.sub(r"[./\s-]", "", valor)
            tamanho = 11 if chave == "cpf" else 14
            if not re.fullmatch(r"[0-9]{%d}" % tamanho, numero):
                raise ValueError(f"Informe {tamanho} dígitos no documento informado.")
            dados[chave] = numero
        elif chave == "preco_atual":
            if not re.fullmatch(r"[0-9]{1,10}([.,][0-9]{1,2})?", valor):
                raise ValueError("Informe um preço com até duas casas decimais, por exemplo 12,50.")
            dados[chave] = Decimal(valor.replace(",", "."))


# Grava o cadastro: UPDATE quando está editando, INSERT quando é novo.
# Tudo numa transação só (registro + contatos do fornecedor).
def salvar(modelo, original, dados, contatos, anteriores):
    tabela, pk, _, _ = modelo
    with cursor_banco() as cursor:
        if original:
            codigo = original[pk]
            # Trava a linha e confere se ninguém alterou o registro desde que a tela abriu.
            cursor.execute(f"SELECT * FROM {tabela} WHERE {pk}=%s FOR UPDATE", (codigo,))
            if cursor.fetchone() != original:
                raise ValueError("Outra operação alterou o registro. Volte à lista e abra-o novamente.")
            if tabela == "Fornecedor":
                cursor.execute("SELECT tipo,valor FROM Contato_Fornecedor WHERE id_fornecedor=%s "
                               "ORDER BY tipo,valor FOR UPDATE", (codigo,))
                if cursor.fetchall() != anteriores:
                    raise ValueError("Os contatos foram alterados. Volte à lista e abra o fornecedor novamente.")
            campos = ", ".join(f"{c}=%s" for c in dados)
            cursor.execute(f"UPDATE {tabela} SET {campos} WHERE {pk}=%s", (*dados.values(), codigo))
        else:
            campos = ", ".join(dados)
            parametros = ", ".join(["%s"] * len(dados))
            cursor.execute(f"INSERT INTO {tabela} ({campos}, ativo) VALUES ({parametros},1)", tuple(dados.values()))
            codigo = cursor.lastrowid
        # Contatos: apaga os antigos e insere a lista nova (é o único DELETE físico dos cadastros).
        if tabela == "Fornecedor":
            cursor.execute("DELETE FROM Contato_Fornecedor WHERE id_fornecedor=%s", (codigo,))
            if contatos:
                cursor.executemany("INSERT INTO Contato_Fornecedor (id_fornecedor,tipo,valor) VALUES (%s,%s,%s)",
                                   [(codigo,tipo,valor) for tipo,valor in contatos])


# Tela genérica de cadastro (CRUD): Consultar, Cadastrar, Editar e Inativar.
# Serve para todas as tabelas de MODELOS; Clientes tem tela própria em clientes.py.
def cadastros(pagina):
    modelo = MODELOS[pagina]
    tabela, pk, nome, campos = modelo
    chave = "cadastro_" + tabela
    tarefa = barra(tabela)
    if msg := st.session_state.pop("resultado_" + tabela, None):
        st.success(msg)
    opcoes = {c: referencias(c) for c in campos if c in REFERENCIAS}
    def voltar(msg=None):
        st.session_state["reset_" + tabela] = True
        st.session_state.pop(chave, None)
        if msg:
            st.session_state["resultado_" + tabela] = msg
        st.rerun()

    if tarefa == "Cadastrar":
        st.session_state[chave] = ("form", {}, [])
    if chave in st.session_state:
        modo, original, anteriores = st.session_state[chave]
        if modo == "inativar":
            st.warning(f"Confirmar a inativação de {original[nome]}?")
            if st.button("Confirmar inativação"):
                # Exclusão lógica: o registro continua no banco com ativo = 0.
                with cursor_banco() as cursor:
                    cursor.execute(f"UPDATE {tabela} SET ativo=0 WHERE {pk}=%s AND ativo=1", (original[pk],))
                voltar("Registro inativado.")
        else:
            st.subheader("Editar cadastro" if original else "Novo cadastro")
            registro = original.get(pk, "novo")
            formulario = f"form_{tabela}_{registro}"
            with (st.container(key=formulario) if tabela == "Produto" else st.form(formulario)):
                dados = {c: campo_formulario(c,rotulo,original.get(c),opcoes,registro) for c,rotulo in campos.items()}
                texto = ""
                if tabela == "Fornecedor":
                    texto = st.text_area("Contatos (um por linha, no formato tipo: valor)",
                                         "\n".join(f"{r['tipo']}: {r['valor']}" for r in anteriores))
                botao = st.button if tabela == "Produto" else st.form_submit_button
                enviar = botao("Salvar", type="primary")
            if enviar:
                try:
                    validar(dados)
                    salvar(modelo, original, dados, ler_contatos(texto), anteriores)
                except ValueError as erro:
                    st.error(str(erro))
                else:
                    voltar("Cadastro salvo.")
        if st.button("Voltar à lista"):
            voltar()
        return

    # Consulta: monta o WHERE com os filtros escolhidos (busca, situação e chaves estrangeiras).
    termo = st.text_input("Buscar por nome, código ou código de barras" if tabela=="Produto" else "Buscar por nome ou código")
    situacao = st.radio("Situação", ["Ativos","Inativos","Todos"], horizontal=True)
    busca = [f"LOCATE(%s,{nome})>0", f"CAST({pk} AS CHAR)=%s"]
    params = [termo,termo]
    if tabela=="Produto":
        busca.append("codigo_barras=%s")
        params.append(termo)
    filtros = ["(" + " OR ".join(busca) + ")"]
    if situacao != "Todos":
        filtros.append("ativo=%s")
        params.append(int(situacao=="Ativos"))
    for c, valores in opcoes.items():
        filtro = st.selectbox("Filtrar por " + campos[c].lower(), list(valores), index=None,
                              placeholder="Escolha uma opção", format_func=lambda i, v=valores: v[i]["nome"] + f" (#{i})")
        if filtro is not None:
            filtros.append(f"{c}=%s")
            params.append(filtro)
    registros = ler(f"SELECT * FROM {tabela} WHERE " + " AND ".join(filtros) + f" ORDER BY {nome},{pk}", tuple(params))
    if not registros:
        st.info("Nenhum cadastro encontrado.")
        return
    exibicao = []
    for r in registros:
        linha = {"Código":r[pk]}
        for c,rotulo in campos.items():
            linha[rotulo] = opcoes[c][r[c]]["nome"] if c in opcoes else r[c]
        linha["Situação"] = "Ativo" if r["ativo"] else "Inativo"
        exibicao.append(linha)
    st.dataframe(exibicao, hide_index=True, width="stretch")
    if tarefa == "Consultar" and tabela != "Fornecedor":
        return
    # Editar / Inativar: escolhe um registro da lista e abre o formulário ou a confirmação.
    por_id = {r[pk]:r for r in registros}
    codigo = st.selectbox("Selecionar cadastro", list(por_id), index=None, placeholder="Escolha um cadastro",
                          format_func=lambda i: f"{por_id[i][nome]} (#{i})")
    if codigo is not None:
        registro = por_id[codigo]
        contatos = contatos_fornecedor(codigo) if tabela=="Fornecedor" else []
        for contato in contatos:
            st.text(f"{contato['tipo']}: {contato['valor']}")
        if tarefa == "Editar" and st.button("Abrir edição"):
            st.session_state[chave] = ("form",registro,contatos)
            st.rerun()
        if tarefa == "Inativar" and registro["ativo"] and st.button("Revisar inativação"):
            st.session_state[chave] = ("inativar",registro,contatos)
            st.rerun()

