# Operações do dia a dia: compras, recebimento, correção de compra, vendas,
# cancelamento, perdas e ajustes, e os históricos. Cada gravação roda numa
# transação (cursor_banco); se um trigger recusar, nada é gravado.
from datetime import date, timedelta
from decimal import Decimal
import streamlit as st
from interface import numero_com_passo, MAX_DINHEIRO, MAX_INTEIRO
from cadastros import cursor_banco, ler

UFS = ["AC","AL","AM","AP","BA","CE","DF","ES","GO","MA","MG","MS","MT","PA","PB","PE",
       "PI","PR","RJ","RN","RO","RR","RS","SC","SE","SP","TO"]


# Selectbox preenchido por um SELECT que devolve as colunas "id" e "nome".
def escolha(rotulo, sql, params=(), opcional=False):
    opcoes = {r["id"]: r["nome"] for r in ler(sql, params)}
    return st.selectbox(rotulo, list(opcoes), index=None if opcional or not opcoes else 0,
                        format_func=lambda i: f"{opcoes[i]} · #{i}", placeholder="Selecionar")


# Lista só funcionários ativos (os triggers também exigem isso).
def funcionario():
    return escolha("Funcionário responsável", "SELECT matricula id,nome FROM Funcionario WHERE ativo ORDER BY nome")


# Depois de gravar: limpa o carrinho/formulário e recarrega a tela com a mensagem.
def finalizar(msg, chave=None):
    if chave:
        st.session_state.pop(chave, None)
    st.session_state["recibo"] = msg
    st.rerun()


# Lista de itens da compra guardada na sessão, com adicionar e remover linha.
def cesta(chave, item, pronto):
    itens = st.session_state.setdefault(chave, [])
    if st.button("Adicionar item", disabled=not pronto):
        itens.append(item)
    if itens:
        st.dataframe(itens, hide_index=True, width="stretch")
        remover = st.selectbox("Linha a remover", range(len(itens)), index=None, placeholder="Escolha uma linha", format_func=lambda n: str(n+1))
        if st.button("Remover linha", disabled=remover is None):
            itens.pop(remover)
            st.rerun()
    return itens


# Registrar compra: grava Compra + Item_Compra. O estoque ainda NÃO aumenta;
# isso só acontece em "Receber compra", quando os lotes são informados.
def compras():
    fornecedor = escolha("Fornecedor", "SELECT id_fornecedor id,razao_social nome FROM Fornecedor WHERE ativo ORDER BY nome")
    resp = funcionario()
    dia = st.date_input("Data da compra", max_value=date.today())
    produto = escolha("Produto", "SELECT cod_produto id,nome FROM Produto WHERE ativo ORDER BY nome")
    qtd = numero_com_passo("Quantidade adquirida", "compra_qtd", 1)
    # Sugere o custo da última compra RECEBIDA do produto (compra pendente
    # ainda pode mudar). O valor continua editável: cada compra guarda o seu.
    ultimo = ler("""SELECT i.custo_unitario, i.id_compra, r.confirmado_em
                    FROM Item_Compra i JOIN Recebimento r USING (id_compra)
                    WHERE i.cod_produto = %s
                    ORDER BY r.confirmado_em DESC, i.id_compra DESC, i.linha DESC
                    LIMIT 1""", (produto,)) if produto else []
    custo = numero_com_passo("Custo unitário (R$)", f"compra_custo_{produto}", 0.0,
                            value=float(ultimo[0]["custo_unitario"]) if ultimo else 0.0)
    if ultimo:
        st.caption(f"Sugestão: custo da última compra recebida (#{ultimo[0]['id_compra']}, "
                   f"recebida em {ultimo[0]['confirmado_em']:%d/%m/%Y}). Altere se o valor da nota for outro.")
    elif produto:
        st.caption("Produto sem compras recebidas: informe o custo da nota fiscal.")
    itens = cesta("itens_compra", {"Produto":produto,"Quantidade":qtd,"Custo":custo}, produto and custo>0)
    if st.button("Registrar compra", type="primary", disabled=not (itens and fornecedor and resp)):
        with cursor_banco() as c:
            c.execute("INSERT INTO Compra (id_fornecedor,matricula_registro,data_compra) VALUES (%s,%s,%s)",(fornecedor,resp,dia))
            codigo = c.lastrowid
            c.executemany("INSERT INTO Item_Compra VALUES (%s,%s,%s,%s,%s)",
                          [(codigo,n,i["Produto"],i["Quantidade"],i["Custo"]) for n,i in enumerate(itens,1)])
        finalizar(f"Compra #{codigo} registrada. Abra Receber compra para distribuir os itens por lote.", "itens_compra")


# Receber compra: para cada item, informa em quais lotes chegou (código, validade,
# quantidade). Grava Lote + Distribuicao + Recebimento numa transação; o trigger
# do Recebimento confere se a soma dos lotes bate com a quantidade comprada.
def receber():
    compra = escolha("Compra pendente", "SELECT c.id_compra id,f.razao_social nome FROM Compra c JOIN Fornecedor f USING(id_fornecedor) LEFT JOIN Recebimento r USING(id_compra) WHERE r.id_compra IS NULL")
    if not compra:
        st.info("Nenhuma compra aguarda recebimento.")
        return
    resp = funcionario()
    itens = ler("SELECT i.*,p.nome FROM Item_Compra i JOIN Produto p USING(cod_produto) WHERE id_compra=%s ORDER BY linha",(compra,))
    distribuicoes = []
    completo = bool(itens)
    for i in itens:
        st.subheader(f"{i['nome']} · {i['qtd_comprada']} unidades")
        chave = f"rec_{compra}_{i['linha']}"
        n = numero_com_passo("Número de lotes", chave, 1, i["qtd_comprada"])
        total = 0
        for j in range(n):
            k = f"{chave}_{j}"
            cols = st.columns(4)
            lote = cols[0].text_input("Código de fabricação",key=k,max_chars=60).strip()
            validade = cols[1].date_input("Validade",value=None,key=k+"v")
            fab = cols[2].date_input("Fabricação (opcional)",value=None,key=k+"f")
            with cols[3]:
                restante = i["qtd_comprada"] - total - (n - j - 1)
                qtd = numero_com_passo("Unidades", k+"q", 1, restante,
                                       value=restante if j == n-1 else 1)
            total += qtd
            completo = completo and bool(lote and validade and (not fab or fab<=validade))
            distribuicoes.append((i,lote,validade,fab,qtd))
        st.caption(f"Distribuído: {total} de {i['qtd_comprada']}")
        completo = completo and total==i["qtd_comprada"]
    if st.button("Confirmar recebimento integral",type="primary",disabled=not (completo and resp)):
        with cursor_banco() as c:
            for i,lote,validade,fab,qtd in distribuicoes:
                # Se o lote já existe (mesmo produto e código), reaproveita o id dele.
                c.execute("INSERT INTO Lote (cod_produto,codigo_fabricacao,validade,fabricado_em,bloqueado) VALUES (%s,%s,%s,%s,0) ON DUPLICATE KEY UPDATE id_lote=LAST_INSERT_ID(id_lote)",(i["cod_produto"],lote,validade,fab))
                lid=c.lastrowid
                c.execute("SELECT validade,fabricado_em FROM Lote WHERE id_lote=%s",(lid,))
                existente=c.fetchone()
                if existente["validade"]!=validade or (fab and existente["fabricado_em"]!=fab):
                    raise ValueError("As datas informadas divergem do lote já cadastrado.")
                c.execute("INSERT INTO Distribuicao VALUES (%s,%s,%s,%s)",(compra,i["linha"],lid,qtd))
            c.execute("INSERT INTO Recebimento VALUES (%s,NOW(),%s)",(compra,resp))
        finalizar(f"Compra #{compra} recebida.")


class CompraAlterada(Exception):
    """A compra mudou no banco depois que o formulário foi aberto."""


def limpar_correcao():
    # Esquece os valores guardados e os campos digitados da compra aberta.
    st.session_state.pop("corrigir_aberta", None)
    st.session_state.pop("corrigir_originais", None)
    for chave in [k for k in st.session_state if k.startswith(("cq_", "cc_"))]:
        del st.session_state[chave]


def corrigir():
    # Só compra PENDENTE pode ser corrigida ou excluída. Depois do recebimento
    # os triggers do banco recusam qualquer alteração (o histórico é imutável).
    compra = escolha("Compra pendente", "SELECT c.id_compra id,CONCAT(f.razao_social,' · ',DATE_FORMAT(c.data_compra,'%d/%m/%Y')) nome FROM Compra c JOIN Fornecedor f USING(id_fornecedor) LEFT JOIN Recebimento r USING(id_compra) WHERE r.id_compra IS NULL ORDER BY c.id_compra DESC")
    if not compra:
        st.info("Nenhuma compra pendente. Compras já recebidas não podem ser alteradas.")
        return
    itens = ler("SELECT i.linha,i.qtd_comprada,i.custo_unitario,p.nome FROM Item_Compra i JOIN Produto p USING(cod_produto) WHERE id_compra=%s ORDER BY linha",(compra,))

    # Guarda os valores de quando a compra foi aberta. Se outra pessoa salvar
    # antes, o UPDATE abaixo não encontra mais esses valores e nada é gravado.
    if st.session_state.get("corrigir_aberta") != compra:
        limpar_correcao()
        st.session_state["corrigir_aberta"] = compra
        st.session_state["corrigir_originais"] = {i["linha"]: (i["qtd_comprada"], i["custo_unitario"]) for i in itens}
    originais = st.session_state["corrigir_originais"]

    st.subheader("Corrigir quantidade ou custo")
    with st.container():
        novos = []
        for i in itens:
            qtd_original, custo_original = originais.get(i["linha"], (i["qtd_comprada"], i["custo_unitario"]))
            cols = st.columns([2,2,2])
            cols[0].markdown(f"**{i['linha']}.** {i['nome']}")
            with cols[1]:
                qtd = numero_com_passo("Quantidade", f"cq_{compra}_{i['linha']}", 1, value=qtd_original)
            with cols[2]:
                custo = numero_com_passo("Custo (R$)", f"cc_{compra}_{i['linha']}", 0.01, value=float(custo_original))
            novos.append((qtd,Decimal(str(round(custo,2))),i["linha"]))
        salvar = st.button("Salvar correções",type="primary")
    if salvar:
        alterados = [(q,c,linha) for q,c,linha in novos if linha not in originais or (q,c)!=originais[linha]]
        if not alterados:
            st.info("Nenhum valor foi alterado.")
        else:
            try:
                with cursor_banco() as c:
                    for q,custo,linha in alterados:
                        if linha not in originais:
                            raise CompraAlterada()
                        qtd_original, custo_original = originais[linha]
                        c.execute("UPDATE Item_Compra SET qtd_comprada=%s,custo_unitario=%s "
                                  "WHERE id_compra=%s AND linha=%s AND qtd_comprada=%s AND custo_unitario=%s",
                                  (q,custo,compra,linha,qtd_original,custo_original))
                        if c.rowcount != 1:
                            raise CompraAlterada()   # sai sem COMMIT: nenhuma linha fica gravada
            except CompraAlterada:
                st.error("Outra pessoa alterou esta compra enquanto você editava. Nada foi salvo. "
                         "Clique em **Recarregar compra** para ver os valores atuais.")
            else:
                limpar_correcao()
                finalizar(f"Compra #{compra} corrigida ({len(alterados)} item(ns)).")
    if st.button("Recarregar compra"):
        limpar_correcao()
        st.rerun()

    st.subheader("Excluir compra")
    st.caption("Use quando a compra foi lançada por engano. O registro será excluído, pois ainda não afetou o estoque.")
    certeza = st.checkbox(f"Confirmo que quero excluir a compra #{compra}",key=f"ce_{compra}")
    if st.button("Excluir compra pendente",disabled=not certeza):
        # Exclusão física (DELETE): permitida só porque a compra ainda não mexeu no estoque.
        with cursor_banco() as c:
            c.execute("SELECT id_compra FROM Compra WHERE id_compra=%s FOR UPDATE", (compra,))
            if not c.fetchone():
                raise ValueError("Esta compra já foi excluída.")
            c.execute("SELECT linha,qtd_comprada,custo_unitario FROM Item_Compra "
                      "WHERE id_compra=%s FOR UPDATE", (compra,))
            atuais = {i["linha"]: (i["qtd_comprada"], i["custo_unitario"]) for i in c.fetchall()}
            if atuais != originais:
                raise ValueError("A compra foi alterada. Recarregue os itens antes de excluir.")
            c.execute("DELETE FROM Distribuicao WHERE id_compra=%s",(compra,))
            c.execute("DELETE FROM Item_Compra WHERE id_compra=%s",(compra,))
            c.execute("DELETE FROM Compra WHERE id_compra=%s",(compra,))
        limpar_correcao()
        finalizar(f"Compra #{compra} excluída.")


# Registrar venda: monta o carrinho por lote e grava Venda + Item_Venda + Pagamento
# numa transação só. O trigger do Pagamento confere validade, bloqueio, receita,
# saldo e valor; se algo falhar, a venda inteira é desfeita.
def vendas():
    resp=funcionario()
    cliente=escolha("Cliente (opcional)", "SELECT id_cliente id,nome FROM Cliente WHERE ativo ORDER BY nome",opcional=True)
    # Só aparecem lotes vendáveis: produto ativo, lote liberado, na validade e com saldo.
    # Produto com prescrição aparece marcado e pede a receita mais abaixo.
    lotes=ler("SELECT l.id_lote,p.nome,l.codigo_fabricacao,p.preco_atual,p.exige_prescricao,s.saldo FROM Lote l JOIN Produto p USING(cod_produto) JOIN Saldo_Lote s USING(id_lote) WHERE p.ativo AND NOT l.bloqueado AND l.validade>=CURRENT_DATE AND s.saldo>0 ORDER BY p.nome,l.validade")
    por_id={r["id_lote"]:r for r in lotes}
    lote=st.selectbox("Produto e lote", list(por_id),format_func=lambda k:f"{por_id[k]['nome']} · {por_id[k]['codigo_fabricacao']} · saldo {por_id[k]['saldo']}"
                      + (" · exige receita" if por_id[k]["exige_prescricao"] else ""))
    itens = st.session_state.setdefault("itens_venda", [])
    if lote is not None:
        atual = next((i for i in itens if i["Lote"] == lote), None)
        saldo = int(por_id[lote]["saldo"])
        qtd = numero_com_passo("Unidades", f"venda_qtd_{lote}", 1, min(saldo, MAX_INTEIRO),
                              value=atual["Quantidade"] if atual else 1)
        preco = numero_com_passo("Preço unitário (R$)", f"venda_preco_{lote}", 0.0,
                                value=float(atual["Preço"] if atual else por_id[lote]["preco_atual"]))
        item = {"Lote": lote, "Produto": por_id[lote]["nome"], "Quantidade": qtd,
                "Preço": Decimal(str(preco)).quantize(Decimal("0.01"))}
        if atual is not None:
            atual.update(item)
            st.caption("As alterações deste lote já aparecem no carrinho.")
        elif st.button("Adicionar item"):
            itens.append(item)
            st.rerun()
    if itens:
        st.dataframe([dict(i, Subtotal=i["Quantidade"] * i["Preço"]) for i in itens],
                     hide_index=True, width="stretch")
        remover = st.selectbox("Linha a remover", range(len(itens)), index=None,
                               format_func=lambda n: f"{n+1} · {itens[n]['Produto']}")
        if st.button("Remover linha", disabled=remover is None):
            itens.pop(remover)
            st.rerun()
    receita, receita_ok = receita_da_venda(resp, itens, por_id)
    bruto = sum((i["Quantidade"] * i["Preço"] for i in itens), Decimal(0))
    desconto = Decimal(str(numero_com_passo("Desconto fixo (R$)", "venda_desconto", 0.0,
                           min(float(bruto), MAX_DINHEIRO), disabled=not itens))).quantize(Decimal("0.01"))
    meio=st.selectbox("Forma de pagamento", ["dinheiro", "pix", "debito", "credito"],
                      format_func={"dinheiro": "Dinheiro", "pix": "Pix", "debito": "Débito", "credito": "Crédito"}.__getitem__)
    st.metric("Total a pagar",f"R$ {bruto-desconto:.2f}")
    st.caption(f"Valor bruto: R$ {bruto:.2f}")
    # Soma o que o carrinho pede de cada lote e compara com o saldo atual.
    demanda = {}
    for item in itens:
        lid = item["Lote"]
        demanda[lid] = demanda.get(lid, 0) + item["Quantidade"]
    estoque_ok = all(lid in por_id and qtd_lote <= por_id[lid]["saldo"]
                     for lid, qtd_lote in demanda.items())
    if not estoque_ok:
        st.warning("O saldo ou a disponibilidade de um lote mudou. Revise os itens do carrinho.")
    total_ok = 0 <= bruto - desconto <= Decimal(str(MAX_DINHEIRO))
    if not total_ok:
        st.warning("O total a pagar excede o limite do campo de pagamento.")
    if st.button("Concluir venda e registrar pagamento",type="primary",disabled=not(itens and resp and estoque_ok and total_ok and receita_ok)):
        with cursor_banco() as c:
            c.execute("INSERT INTO Venda (data_hora,matricula_vendedor,id_cliente,desconto_fixo) VALUES (NOW(),%s,%s,%s)",(resp,cliente,desconto))
            codigo=c.lastrowid
            c.executemany("INSERT INTO Item_Venda VALUES (%s,%s,%s,%s,%s)",[(codigo,n,i["Lote"],i["Quantidade"],i["Preço"]) for n,i in enumerate(itens,1)])
            # A receita entra antes do pagamento: é o trigger do pagamento que confere.
            if receita:
                c.execute("INSERT INTO Receita VALUES (%s,%s,%s,%s,%s,%s)",(codigo,*receita))
            c.execute("INSERT INTO Pagamento VALUES (%s,NOW(),%s,%s)",(codigo,meio,bruto-desconto))
        finalizar(f"Venda #{codigo} concluída.", "itens_venda")


# RN13: se o carrinho tem produto com prescrição, pede os dados da receita.
# Só farmacêutico vende, e a receita vale 30 dias (o trigger confere de novo).
def receita_da_venda(resp, itens, por_id):
    controlados = sorted({i["Produto"] for i in itens
                          if i["Lote"] in por_id and por_id[i["Lote"]]["exige_prescricao"]})
    if not controlados:
        return None, True
    st.subheader("Receita médica")
    st.caption(f"Exigida para: {', '.join(controlados)}. Vale receita emitida nos últimos 30 dias.")
    cols = st.columns([3, 1, 1])
    prescritor = cols[0].text_input("Médico (prescritor)", max_chars=150).strip()
    crm = cols[1].text_input("CRM", max_chars=10).strip()
    uf = cols[2].selectbox("UF do CRM", UFS, index=UFS.index("BA"))
    cols = st.columns([3, 1])
    paciente = cols[0].text_input("Paciente", max_chars=150).strip()
    hoje = date.today()
    emissao = cols[1].date_input("Data da receita", value=None,
                                 min_value=hoje - timedelta(days=30), max_value=hoje)
    crm_ok = crm.isdigit() and len(crm) >= 4
    if crm and not crm_ok:
        st.warning("O CRM deve ter só números (de 4 a 10 dígitos).")
    cargo = ler("SELECT cargo FROM Funcionario WHERE matricula=%s", (resp,))[0]["cargo"] if resp else None
    if cargo != "Farmacêutico":
        st.warning("Só farmacêutico pode vender produto com receita. Troque o funcionário responsável.")
    ok = bool(prescritor and crm_ok and paciente and emissao) and cargo == "Farmacêutico"
    return (prescritor, crm, uf, paciente, emissao), ok


# Cancelar venda: grava um Cancelamento. A venda não é apagada; a view de
# movimentação passa a contar o estorno e o saldo dos lotes volta.
def cancelar():
    venda=escolha("Venda concluída","SELECT p.id_venda id,CONCAT(p.concluida_em,' · R$ ',p.valor_pago) nome FROM Pagamento p LEFT JOIN Cancelamento c USING(id_venda) WHERE c.id_venda IS NULL ORDER BY p.concluida_em DESC")
    resp=funcionario()
    motivo=st.text_area("Justificativa",max_chars=255).strip()
    st.caption("O cancelamento devolve todos os itens aos lotes de origem.")
    if st.button("Confirmar cancelamento integral",disabled=not(venda and resp and motivo),type="primary"):
        with cursor_banco() as c:
            c.execute("INSERT INTO Cancelamento VALUES (%s,NOW(),%s,%s)",(venda,resp,motivo))
        finalizar(f"Venda #{venda} cancelada.")


# Perdas e ajustes: grava uma Ocorrencia_Estoque com motivo e responsável.
# Perda e ajuste negativo ficam limitados ao saldo do lote.
def ajustar():
    lotes = {r["id_lote"]: r for r in ler("SELECT l.id_lote,p.nome,l.codigo_fabricacao,s.saldo "
             "FROM Lote l JOIN Produto p USING(cod_produto) JOIN Saldo_Lote s USING(id_lote)")}
    lote = st.selectbox("Produto e lote", list(lotes), format_func=lambda k:
                        f"{lotes[k]['nome']} · {lotes[k]['codigo_fabricacao']} · saldo {lotes[k]['saldo']}")
    resp=funcionario()
    natureza=st.selectbox("Tipo de ocorrência",["perda","ajuste positivo","ajuste negativo"])
    limite = MAX_INTEIRO
    if lote and natureza != "ajuste positivo":
        limite = min(int(lotes[lote]["saldo"]), MAX_INTEIRO)
    if not lote or limite < 1:
        st.info("Selecione um lote com saldo para registrar a saída." if lote else "Nenhum lote cadastrado.")
        return
    qtd = numero_com_passo("Quantidade", f"ajuste_qtd_{lote}", 1, limite)
    motivo=st.text_area("Motivo",max_chars=255).strip()
    if st.button("Registrar ocorrência",type="primary",disabled=not(lote and resp and motivo)):
        with cursor_banco() as c:
            c.execute("INSERT INTO Ocorrencia_Estoque (id_lote,matricula_responsavel,data_hora,natureza,quantidade,motivo) VALUES (%s,%s,NOW(),%s,%s,%s)",(lote,resp,natureza,qtd,motivo))
        finalizar("Ocorrência registrada.")


# Históricos de compras, de vendas e de movimentações por lote, com filtro de período.
# A situação (pendente/recebida, concluída/cancelada) é calculada no SELECT.
def historico(pagina):
    inicio=st.date_input("Data inicial",date.today()-timedelta(days=30))
    fim=st.date_input("Data final",date.today())
    if inicio>fim:
        st.warning("A data final deve ser igual ou posterior à inicial.")
        return
    produto=escolha("Filtrar por produto","SELECT cod_produto id,nome FROM Produto ORDER BY nome",opcional=True)
    if pagina=="Histórico de compras":
        fornecedor=escolha("Fornecedor","SELECT id_fornecedor id,razao_social nome FROM Fornecedor",opcional=True)
        situacao=st.selectbox("Situação",["Todas","Recebida","Pendente"])
        dados=ler("""SELECT c.id_compra Compra,c.data_compra Data,f.razao_social Fornecedor,p.nome Produto,i.qtd_comprada Quantidade,i.custo_unitario Custo,IF(r.id_compra IS NULL,'Pendente','Recebida') Situação FROM Compra c JOIN Fornecedor f USING(id_fornecedor) JOIN Item_Compra i USING(id_compra) JOIN Produto p USING(cod_produto) LEFT JOIN Recebimento r USING(id_compra) WHERE c.data_compra BETWEEN %s AND %s AND (%s IS NULL OR p.cod_produto=%s) AND (%s IS NULL OR f.id_fornecedor=%s) HAVING (%s='Todas' OR Situação=%s) ORDER BY Compra DESC""",(inicio,fim,produto,produto,fornecedor,fornecedor,situacao,situacao))
    elif pagina=="Histórico de vendas":
        cliente=escolha("Cliente","SELECT id_cliente id,nome FROM Cliente",opcional=True)
        situacao=st.selectbox("Situação",["Todas","Concluída","Cancelada","Em aberto"])
        dados=ler("""SELECT v.id_venda Venda,v.data_hora Data,cl.nome Cliente,pg.valor_pago Total,CONCAT(r.prescritor,' · CRM ',r.crm,'/',r.uf_crm) Receita,CASE WHEN x.id_venda IS NOT NULL THEN 'Cancelada' WHEN pg.id_venda IS NULL THEN 'Em aberto' ELSE 'Concluída' END Situação FROM Venda v LEFT JOIN Cliente cl USING(id_cliente) LEFT JOIN Receita r USING(id_venda) LEFT JOIN Pagamento pg USING(id_venda) LEFT JOIN Cancelamento x USING(id_venda) WHERE DATE(v.data_hora) BETWEEN %s AND %s AND (%s IS NULL OR v.id_cliente=%s) AND (%s IS NULL OR EXISTS(SELECT 1 FROM Item_Venda i JOIN Lote l USING(id_lote) WHERE i.id_venda=v.id_venda AND l.cod_produto=%s)) HAVING (%s='Todas' OR Situação=%s) ORDER BY Venda DESC""",(inicio,fim,cliente,cliente,produto,produto,situacao,situacao))
        st.metric("Valor das vendas concluídas na seleção",f"R$ {sum(r['Total'] for r in dados if r['Situação']=='Concluída'):.2f}")
    else:
        lote=escolha("Lote","SELECT id_lote id,codigo_fabricacao nome FROM Lote WHERE (%s IS NULL OR cod_produto=%s)",(produto,produto),True)
        dados=ler("""SELECT m.data_hora Data,p.nome Produto,l.codigo_fabricacao Lote,m.natureza Movimento,m.origem Operação,m.linha Linha,m.variacao Unidades,m.matricula Responsável,m.motivo Motivo FROM Movimentacao_Estoque m JOIN Lote l USING(id_lote) JOIN Produto p USING(cod_produto) WHERE DATE(m.data_hora) BETWEEN %s AND %s AND (%s IS NULL OR l.cod_produto=%s) AND (%s IS NULL OR m.id_lote=%s) ORDER BY m.data_hora DESC""",(inicio,fim,produto,produto,lote,lote))
    if dados:
        st.dataframe(dados,hide_index=True,width="stretch")
    else:
        st.info("Nenhum registro no período e filtros selecionados.")
