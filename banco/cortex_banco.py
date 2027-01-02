#!/usr/bin/env python3
"""Banco de estado do córtex, em MySQL, montado a partir das definições. Padrão de nomes no ADR 0016.

  cortex_banco.py ddl               escreve banco/ddl/*.sql a partir das definições
  cortex_banco.py ddl --conferir    falha se o SQL gravado difere das definições
  cortex_banco.py criar             cria o banco do ambiente e carrega o catálogo. Recusa se ele já existe
  cortex_banco.py atualizar         acrescenta ao banco as tabelas novas e recarrega o catálogo. Não altera tabela que existe
  cortex_banco.py publicar          lê da entrada padrão o que foi publicado no AWX e grava no catálogo do portal
  cortex_banco.py publicadas        mostra o que está no catálogo do portal
  cortex_banco.py usuarios          cria os usuários, cada um só com o que precisa
  cortex_banco.py destravar ID --motivo TEXTO   fecha uma execução que parou no meio, depois de uma pessoa conferir o recurso

Conexão: CORTEX_BANCO_HOST, _PORTA, _USUARIO, _SENHA e _NOME. Sem senha no ambiente, usa plataforma/.local/segredos.env.
"""
import argparse
import datetime
import json
import os
import pathlib
import re
import sys

import pymysql
import yaml

AQUI = pathlib.Path(__file__).resolve().parent
CORTEX = pathlib.Path(os.environ.get("CORTEX_DEFINICOES", AQUI.parent / "cortex"))
SEGREDOS = AQUI.parent / "plataforma/.local/segredos.env"
TIPOS = {"texto": "text", "numero": "bigint", "booleano": "boolean", "data_hora": "datetime(6)",
         "lista": "json", "objeto": "json", "referencia": "text", "escolha": "varchar(32)"}
LEITOR = getattr(yaml, "CSafeLoader", yaml.SafeLoader)
EXECUCOES, ESPERADO, DESVIOS, HISTORICO = "base_execucoes", "base_drift_esperado", "base_drift_desvios", "base_historico"
SEM_HISTORICO = ("visto_por_ultimo", "status_drift")   # mudam a cada coleta e não são mudança do recurso


class LeituraSuspeita(Exception):
    """A coleta veio de um jeito que não dá para confiar. Nada foi alterado."""


def ler(p):
    return yaml.load(pathlib.Path(p).read_text(), Loader=LEITOR)


def tecnologias():
    for p in sorted((CORTEX / "2-tecnologias").glob("*/*/technology.yaml")):
        yield ler(p)


def base():
    return ler(CORTEX / "0-base/campos-obrigatorios.yaml")


def raiz_de(t):
    return f"tb_{t['dominio']}__{t['nome']}".replace("-", "_")


def herdada(t, nome):
    return f"{raiz_de(t)}__{nome}"


def itens(t):
    return [t["modelo"], *t["sub_recursos"]]


def texto_sql(s):
    return "'" + s.replace("\\", "\\\\").replace("'", "''") + "'"


def agora_utc():
    return datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)


# DDL ------------------------------------------------------------------------
def coluna(c, comentario):
    tipo = f"varchar({c['tamanho']})" if "tamanho" in c else TIPOS[c["tipo"]]
    vazio = c.get("opcional", not c.get("obrigatorio", True))
    linha = f"  `{c['nome']}` {tipo}{'' if vazio else ' not null'}"
    if "valores" in c:
        linha += f" check (`{c['nome']}` in ({', '.join(texto_sql(v) for v in c['valores'])}))"
    return linha + f" comment {texto_sql(comentario)}"


def criar_tabela(nome, linhas, comentario):
    return f"create table {nome} (\n" + ",\n".join(linhas) + f"\n) comment {texto_sql(comentario)};\n"


def gatilho(nome, quando, tabela, corpo):
    return f"create trigger {nome} {quando} on {tabela} for each row\n{corpo};\n"


def recurso_sql(t, item, b):
    nome, pai = item["tabela"], None if item is t["modelo"] else t["modelo"]["tabela"]
    campos = b["campos"] + (b["campos_de_sub_recurso"] if pai else [])
    linhas = [coluna(c, c["regra"]) for c in campos]
    linhas += [coluna(c, f"{c['descricao']}. Fonte: {c['fonte']['nome']} {c['fonte']['campo']}") for c in item["campos_proprios"]]
    linhas += ["  primary key (id_recurso)", "  index por_raiz (id_raiz)", "  index por_escopo (escopo)",
               "  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome)",
               f"  constraint {nome}_dela check (dominio = {texto_sql(t['dominio'])} and tecnologia = {texto_sql(t['nome'])})",
               f"  constraint {nome}_apr check (origem = 'configurado' or status_drift = 'nao_avaliado')"]
    if pai:
        linhas.append(f"  foreign key (id_recurso_pai) references {pai} (id_recurso)")
    sql = criar_tabela(nome, linhas, item.get("descricao", t["descricao"]))

    todos = [c["nome"] for c in campos + item["campos_proprios"] if c["nome"] not in SEM_HISTORICO]
    antes, depois = (f"json_object({', '.join(f'{texto_sql(n)}, {lado}.`{n}`' for n in todos)})" for lado in ("old", "new"))
    grava = f"insert into {herdada(t, HISTORICO)} (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('{nome}', "
    sql += gatilho(f"{nome}__ai", "after insert", nome, f"  {grava}new.id_recurso, new.id_raiz, 'criado', null, {depois}, utc_timestamp(6))")
    sql += gatilho(f"{nome}__ad", "after delete", nome, f"  {grava}old.id_recurso, old.id_raiz, 'apagado', {antes}, null, utc_timestamp(6))")
    sql += gatilho(f"{nome}__au", "after update", nome,
                   f"  {grava[:grava.index(' values')]}\n  select '{nome}', new.id_recurso, new.id_raiz,\n"
                   "    case when old.removido_em is null and new.removido_em is not null then 'removido'\n"
                   "         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,\n"
                   f"    {antes},\n    {depois}, utc_timestamp(6)\n  from dual where not ({antes} <=> {depois})")
    return sql


def recusa(tabela, sufixo, quando, texto, condicao=None):
    corpo = f"signal sqlstate '45000' set message_text = {texto_sql(texto)}"
    if condicao:
        corpo = f"begin if {condicao} then {corpo}; end if; end"
    return gatilho(f"{tabela}__{sufixo}", quando, tabela, "  " + corpo)


def herdadas_sql(t, b):
    extras = {
        EXECUCOES: ["  primary key (id)", "  index por_raiz (id_raiz)",
                    "  trava char(64) as (if(resultado = 'em_andamento', sha2(id_raiz, 256), null)) stored comment 'Impede duas execuções abertas na mesma raiz'",
                    "  unique key uma_por_raiz (trava)", "  check (solicitante <> '')"],
        ESPERADO: ["  primary key (tabela, id_recurso, campo)", "  index por_raiz (id_raiz)", "  index por_escopo (escopo)"],
        DESVIOS: ["  id bigint auto_increment primary key",
                  "  aberto char(64) as (if(resolvido_em is null, sha2(concat_ws('|', tabela, id_recurso, coalesce(campo, '')), 256), null)) stored"
                  " comment 'Impede o mesmo desvio aberto duas vezes'",
                  "  unique key um_aberto (aberto)", "  index por_raiz (id_raiz)", "  index por_escopo (escopo)"],
        HISTORICO: ["  id bigint auto_increment primary key", "  index por_recurso (id_recurso, quando)", "  index por_raiz (id_raiz, quando)"],
    }
    partes = []
    for h in b["tabelas_herdadas"]:
        nome = herdada(t, h["nome"])
        partes.append(criar_tabela(nome, [coluna(c, c["regra"]) for c in h["campos"]] + extras[h["nome"]], h["guarda"]))
    exe, his = herdada(t, EXECUCOES), herdada(t, HISTORICO)
    fixos = [c["nome"] for h in b["tabelas_herdadas"] if h["nome"] == EXECUCOES for c in h["campos"] if c["nome"] != "estado_gravado_em"]
    mudou = " or ".join(f"not (old.`{c}` <=> new.`{c}`)" for c in fixos)
    partes += [recusa(his, "bu", "before update", "O histórico não aceita alteração"),
               recusa(his, "bd", "before delete", "O histórico não aceita exclusão"),
               recusa(exe, "bd", "before delete", "Execução não pode ser apagada"),
               recusa(exe, "bu", "before update", "Execução terminada não muda mais", f"old.resultado <> 'em_andamento' and ({mudou})")]
    return partes


def ddl(t, b):
    aviso = "-- Gerado das definições por cortex_banco.py. Não edite: mude a definição e gere de novo.\n\n"
    return aviso + "\n".join(herdadas_sql(t, b) + [recurso_sql(t, i, b) for i in itens(t)])


def views(todas, b):
    """Juntam as tabelas herdadas: uma por domínio e uma geral. Só leitura."""
    partes = ["-- Gerado das definições por cortex_banco.py. Não edite.\n"]
    for h in b["tabelas_herdadas"]:
        if h["nome"] == ESPERADO:
            continue
        nome = h["nome"].removeprefix("base_")
        campos = ", ".join(f"`{c['nome']}`" for c in h["campos"])
        por_dominio = {}
        for t in todas:
            por_dominio.setdefault(t["dominio"], []).append(
                f"select {texto_sql(t['dominio'])} as dominio, {texto_sql(t['nome'])} as tecnologia, {campos} from {herdada(t, h['nome'])}")
        for dominio, selects in por_dominio.items():
            partes.append(f"create view vw_{dominio.replace('-', '_')}__{nome} as\n" + "\nunion all ".join(selects) + ";\n")
        partes.append(f"create view vw_base__{nome} as\n" + "\nunion all ".join(
            f"select * from vw_{d.replace('-', '_')}__{nome}" for d in por_dominio) + ";\n")
    return "\n".join(partes)


def arquivos_ddl():
    b, todas = base(), list(tecnologias())
    return {**{f"{raiz_de(t).removeprefix('tb_')}.sql": ddl(t, b) for t in todas}, "views.sql": views(todas, b)}


def comandos(sql):
    """Separa o SQL em comandos. Os arquivos só têm ';' em fim de linha quando o comando acaba."""
    for parte in re.split(r";\n", sql):
        parte = "\n".join(x for x in parte.splitlines() if not x.startswith("--")).strip()
        if parte:
            yield parte


# Conexão e criação -------------------------------------------------------------
def segredo(nome):
    if SEGREDOS.exists():
        return dict(x.split("=", 1) for x in SEGREDOS.read_text().split()).get(nome, "")
    return ""


def conectar(banco=None, usuario=None, senha=None):
    e = os.environ.get
    return pymysql.connect(host=e("CORTEX_BANCO_HOST", "127.0.0.1"), port=int(e("CORTEX_BANCO_PORTA", "3307")),
                           user=usuario or e("CORTEX_BANCO_USUARIO", "root"),
                           password=senha or e("CORTEX_BANCO_SENHA") or segredo("MYSQL_ROOT_SENHA"),
                           database=banco, charset="utf8mb4", connect_timeout=10, autocommit=False,
                           init_command="set time_zone = '+00:00'")


def nome_do_banco():
    nome = os.environ.get("CORTEX_BANCO_NOME", "cortex_tst")
    if not re.fullmatch(r"cortex_[a-z]{2,8}", nome):
        sys.exit("O nome do banco é cortex_<ambiente>, como cortex_tst")
    return nome


def criar(con, nome, recriar=False):
    """Cria o banco. Só recria o de testes automáticos, cortex_ci."""
    with con.cursor() as c:
        if recriar:
            if nome != "cortex_ci":
                raise ValueError("só o cortex_ci pode ser recriado")
            c.execute(f"drop database if exists {nome}")
        c.execute("select count(*) from information_schema.tables where table_schema = %s", (nome,))
        if c.fetchone()[0]:
            sys.exit(f"O banco {nome} já tem tabelas. Nada foi alterado.")
        c.execute(f"create database if not exists {nome}")
        c.execute(f"alter database {nome} character set utf8mb4 collate utf8mb4_0900_bin")
        c.execute(f"use {nome}")
        for comando in comandos((AQUI / "nucleo.sql").read_text()):
            c.execute(comando)
        arquivos = arquivos_ddl()
        finais = arquivos.pop("views.sql")
        for sql in [*arquivos.values(), finais]:
            for comando in comandos(sql):
                c.execute(comando)
        carregar_catalogo(c)
    con.commit()


def atualizar(con, nome):
    """Acrescenta as tabelas que faltam, refaz as views e recarrega o catálogo. Nunca altera nem apaga tabela."""
    arquivos = arquivos_ddl()
    finais = arquivos.pop("views.sql")
    with con.cursor() as c:
        c.execute("select table_name from information_schema.tables where table_schema = %s and table_type = 'BASE TABLE'", (nome,))
        tem, novas = {x[0] for x in c.fetchall()}, set()
        for sql in [(AQUI / "nucleo.sql").read_text(), *arquivos.values()]:
            for comando in comandos(sql):
                # A tabela, ou a tabela do trigger.
                alvo = re.match(r"create table (\w+)|create trigger \w+ \w+ \w+ on (\w+)", comando)
                alvo = alvo[1] or alvo[2]
                if alvo not in tem:
                    c.execute(comando)
                    novas.add(alvo)
        for comando in comandos(finais):
            c.execute(comando.replace("create view", "create or replace view", 1))
        carregar_catalogo(c)
        faltam = []
        for t in tecnologias():
            for i in itens(t):
                c.execute("select column_name from information_schema.columns where table_schema = %s and table_name = %s", (nome, i["tabela"]))
                colunas = {x[0] for x in c.fetchall()}
                faltam += [f"{i['tabela']}.{x['nome']}" for x in i["campos_proprios"] if x["nome"] not in colunas]
    con.commit()
    return sorted(novas), faltam


def publicar(con, publicadas):
    """Grava o que configurar.py pôs no AWX. É esta tabela que o portal lê."""
    with con.cursor() as c:
        for p in publicadas:
            c.execute("insert into tb_base__catalogo_publicacoes values (%s,%s,%s,%s,%s,%s,%s,utc_timestamp(6)) as n on duplicate key update "
                      "versao=n.versao, contrato=n.contrato, modelo_awx=n.modelo_awx, fluxo_awx=n.fluxo_awx, publicado_em=n.publicado_em",
                      (p["dominio"], p["tecnologia"], p["capacidade"], p["versao"], json.dumps(p["contrato"], ensure_ascii=False),
                       p["modelo_awx"], p["fluxo_awx"]))
    con.commit()


def carregar_catalogo(c):
    grava = "insert into tb_base__catalogo_{} values ({}) as n on duplicate key update {}"
    for p in sorted((CORTEX / "1-dominios").glob("*/domain.yaml")):
        d = ler(p)
        c.execute(grava.format("dominios", "%s,%s,%s,%s", "tipo=n.tipo, dono=n.dono, status=n.status"), (d["nome"], d["tipo"], d["dono"], d["status"]))
        for t in d["tecnologias"]:
            c.execute(grava.format("tecnologias", "%s,%s,%s,%s", "status=n.status, limite=n.limite"), (d["nome"], t["nome"], t["status"], t["limite"]))
    for t in tecnologias():
        for x in t["capacidades"]:
            contrato = CORTEX / "2-tecnologias" / t["dominio"] / t["nome"] / "capacidades" / x["nome"] / "contract.yaml"
            role = ler(contrato)["execucao"]["role"] if contrato.exists() else None
            c.execute(grava.format("capacidades", "%s,%s,%s,%s,%s,%s,%s", "status=n.status, tipo=n.tipo, intencao=n.intencao, role=n.role"),
                      (t["dominio"], t["nome"], x["nome"], x["status"], x["tipo"], x["intencao"], role))


def usuarios(con, nome, senhas):
    """Ninguém além do administrador altera o histórico, nem por engano: falta a permissão e há um trigger que recusa."""
    acesso = {"consulta": ["select on {b}.*"],
              "portal": ["select on {b}.*", "insert, update on {b}.tb_portal__pedidos"],
              "execucao": [], "coletor": ["select on {b}.*"]}
    for t in tecnologias():
        exe = herdada(t, EXECUCOES)
        acesso["execucao"].append("select, insert, update on {b}." + exe)
        acesso["coletor"] += ["update on {b}." + exe, "insert, update, delete on {b}." + herdada(t, ESPERADO),
                              "insert, update on {b}." + herdada(t, DESVIOS)]
        acesso["coletor"] += ["insert, update on {b}." + i["tabela"] for i in itens(t)]
    with con.cursor() as c:
        for usuario, permissoes in acesso.items():
            c.execute("create user if not exists %s@'%%'", (usuario,))
            c.execute("alter user %s@'%%' identified by %s", (usuario, senhas[usuario]))
            c.execute("revoke all privileges, grant option from %s@'%%'", (usuario,))
            for p in permissoes:
                c.execute(f"grant {p.format(b=nome)} to %s@'%%'", (usuario,))
    con.commit()


# Estado ------------------------------------------------------------------------
def extrair(no, caminho):
    """Segue o `fonte.campo` do modelo dentro da resposta da API."""
    for parte in caminho.split("."):
        no = (no or {}).get(parte) if isinstance(no, dict) else None
    return no


def valor(campo, bruto):
    if campo["tipo"] == "referencia":
        return bruto.get("id") if isinstance(bruto, dict) else bruto
    return bruto


def linhas(t, recurso):
    """(item do modelo, id, id do pai, dados) do recurso principal e de cada sub-recurso."""
    if not recurso:
        return
    principal = t["modelo"]
    yield principal, recurso["id"].lower(), None, {c["nome"]: valor(c, extrair(recurso, c["fonte"]["campo"])) for c in principal["campos_proprios"]}
    for s in t["sub_recursos"]:
        colecao = s["campos_proprios"][0]["fonte"]["campo"].split("[]")[0]
        for item in extrair(recurso, colecao) or []:
            dados = {c["nome"]: valor(c, extrair(item, c["fonte"]["campo"].split("[].", 1)[1])) for c in s["campos_proprios"]}
            yield s, item["id"].lower(), recurso["id"].lower(), dados


def comparaveis(t, recurso):
    """{(tabela, id): {campo: valor}}, só com os campos que geram drift."""
    return {(i["tabela"], rid): {k: dados[k] for k in i["drift"]["comparar"]} for i, rid, _, dados in linhas(t, recurso)}


def J(v):
    return json.dumps(v, ensure_ascii=False)


def gravar_raiz(c, t, id_raiz, recurso, escopo, ambiente, dono, agora, fonte):
    """Deixa as linhas de uma raiz iguais ao recurso lido. O que sumiu é marcado, nunca apagado."""
    vistos = {}
    for item, rid, pai, dados in linhas(t, recurso):
        vistos.setdefault(item["tabela"], []).append(rid)
        tipos = {x["nome"]: x["tipo"] for x in item["campos_proprios"]}
        linha = {"id_recurso": rid, "dominio": t["dominio"], "tecnologia": t["nome"], "ambiente": ambiente, "escopo": escopo, "id_raiz": id_raiz,
                 "dono": dono, "origem": "configurado", "coletado_de": fonte, "visto_por_ultimo": agora, "removido_em": None,
                 "status_drift": "nao_avaliado", **{k: J(v) if tipos[k] in ("lista", "objeto") and v is not None else v for k, v in dados.items()}}
        if pai:
            linha["id_recurso_pai"] = pai
        fixos = ("id_recurso", "status_drift")
        c.execute(f"insert into {item['tabela']} ({', '.join(f'`{n}`' for n in linha)}) values ({', '.join(['%s'] * len(linha))}) as n "
                  f"on duplicate key update {', '.join(f'`{n}` = n.`{n}`' for n in linha if n not in fixos)}", list(linha.values()))
    for item in itens(t):
        ids = vistos.get(item["tabela"], [])
        fora = f" and id_recurso not in ({', '.join(['%s'] * len(ids))})" if ids else ""
        c.execute(f"update {item['tabela']} set removido_em = %s, status_drift = 'nao_avaliado' where id_raiz = %s and removido_em is null{fora}",
                  (agora, id_raiz, *ids))


def coletar(con, t, escopo, recursos, ambiente, dono, fonte, lido_em=None):
    """Grava a leitura completa de um escopo e compara com o esperado. Devolve os desvios abertos do escopo.

    Não toca em outro escopo, nem em raiz com execução aberta ou terminada depois do começo da leitura.
    """
    lido_em = lido_em or agora_utc()
    escopo, por_raiz = escopo.lower(), {}
    for r in recursos:
        if not r["id"].lower().startswith(escopo + "/"):
            raise LeituraSuspeita(f"{r['id']} não é do escopo {escopo}")
        por_raiz[r["id"].lower()] = r
    exe, principal = herdada(t, EXECUCOES), t["modelo"]["tabela"]
    try:
        with con.cursor() as c:
            c.execute(f"select id_raiz from {exe} where escopo = %s and (resultado = 'em_andamento' or fim >= %s "
                      "or (resultado = 'aplicado' and estado_gravado_em is null))", (escopo, lido_em))
            ocupadas = {x[0] for x in c.fetchall()}
            c.execute(f"select id_recurso from {principal} where escopo = %s and removido_em is null", (escopo,))
            ativas = {x[0] for x in c.fetchall()}
            if not por_raiz and ativas - ocupadas:
                raise LeituraSuspeita(f"a leitura de {escopo} veio vazia, e o banco tem {len(ativas)} recursos")
            for id_raiz in sorted((ativas | set(por_raiz)) - ocupadas):
                gravar_raiz(c, t, id_raiz, por_raiz.get(id_raiz), escopo, ambiente, dono, lido_em, fonte)
            atual = {}
            for id_raiz, r in por_raiz.items():
                if id_raiz not in ocupadas:
                    atual.update({k: (id_raiz, v) for k, v in comparaveis(t, r).items()})
            desvios = comparar(c, t, escopo, atual, ocupadas, lido_em)
        con.commit()
        return desvios
    except BaseException:
        con.rollback()
        raise


def comparar(c, t, escopo, atual, ocupadas, agora):
    c.execute(f"select tabela, id_recurso, id_raiz, campo, valor from {herdada(t, ESPERADO)} where escopo = %s", (escopo,))
    esperado = {}
    for tab, rid, id_raiz, campo, v in c.fetchall():
        if id_raiz not in ocupadas:
            esperado.setdefault((tab, rid), (id_raiz, {}))[1][campo] = json.loads(v)
    achados = {}
    for chave, (id_raiz, campos) in esperado.items():
        if chave not in atual:
            achados[(*chave, None)] = ("removido", id_raiz, campos, None)
            continue
        for campo, v in campos.items():
            lido = atual[chave][1].get(campo)
            if lido != v:
                achados[(*chave, campo)] = ("alterado", id_raiz, v, lido)
    for chave, (id_raiz, campos) in atual.items():
        if esperado and chave not in esperado:
            achados[(*chave, None)] = ("criado_por_fora", id_raiz, None, campos)
    tab_desvios = herdada(t, DESVIOS)
    c.execute(f"select id, tabela, id_recurso, campo, id_raiz, encontrado, tipo from {tab_desvios} where resolvido_em is null and escopo = %s", (escopo,))
    abertos = {}
    for ident, tab, rid, campo, id_raiz, encontrado, tipo in c.fetchall():
        if id_raiz in ocupadas:
            continue
        achado = achados.get((tab, rid, campo))
        if achado and achado[0] == tipo and achado[3] == json.loads(encontrado):
            abertos[(tab, rid, campo)] = ident
        else:   # resolvido, ou mudou de novo: fecha este e abre outro
            c.execute(f"update {tab_desvios} set resolvido_em = %s where id = %s", (agora, ident))
    for (tab, rid, campo), (tipo, id_raiz, e, lido) in achados.items():
        if (tab, rid, campo) not in abertos:
            c.execute(f"insert into {tab_desvios} (tabela, id_recurso, escopo, id_raiz, tipo, campo, esperado, encontrado, visto_em) "
                      "values (%s,%s,%s,%s,%s,%s,%s,%s,%s)", (tab, rid, escopo, id_raiz, tipo, campo, J(e), J(lido), agora))
    com = {(tab, rid) for tab, rid, _ in achados}
    for tab, rid in atual:
        estado = "com_drift" if (tab, rid) in com else ("sem_drift" if (tab, rid) in esperado else "nao_avaliado")
        c.execute(f"update {tab} set status_drift = %s where id_recurso = %s", (estado, rid))
    return [(tab, rid.rsplit("/", 1)[-1], achado[0], campo) for (tab, rid, campo), achado in sorted(achados.items(), key=str)]


def gravar_esperado(c, t, escopo, id_raiz, chave, campos, execucao, agora):
    for campo, v in campos.items():
        c.execute(f"insert into {herdada(t, ESPERADO)} (tabela, id_recurso, campo, escopo, id_raiz, valor, execucao, desde) "
                  "values (%s,%s,%s,%s,%s,%s,%s,%s) as n on duplicate key update valor = n.valor, execucao = n.execucao, desde = n.desde",
                  (*chave, campo, escopo, id_raiz, J(v), execucao, agora))


def adotar(con, t, escopo, recurso):
    """Carga inicial: aceita como esperado o que existe hoje em uma raiz. Só quando ela ainda não tem nada esperado."""
    escopo, id_raiz = escopo.lower(), recurso["id"].lower()
    with con.cursor() as c:
        c.execute(f"select count(*) from {herdada(t, ESPERADO)} where id_raiz = %s", (id_raiz,))
        novo = c.fetchone()[0] == 0
        if novo:
            for chave, campos in comparaveis(t, recurso).items():
                gravar_esperado(c, t, escopo, id_raiz, chave, campos, None, agora_utc())
    con.commit()
    return novo


def adotar_se_banco_vazio(con, t, escopo, recurso):
    """Adota na primeira carga de um escopo. Depois dela, gateway desconhecido é desvio."""
    with con.cursor() as c:
        c.execute(f"select count(*) from {t['modelo']['tabela']} where escopo = %s", (escopo.lower(),))
        vazio = c.fetchone()[0] == 0
    con.commit()
    return vazio and adotar(con, t, escopo, recurso)


def aplicar_execucoes(con, t, dono, fonte):
    """Leva cada execução terminada para o estado e o esperado, na ordem em que ocorreram. Devolve quantas levou.

    O esperado só muda onde o recurso mudou entre antes e depois. Um desvio que já existia continua aparecendo.
    """
    exe, total = herdada(t, EXECUCOES), 0
    with con.cursor() as c:
        c.execute(f"select id from {exe} where resultado <> 'em_andamento' and estado_gravado_em is null order by fim, id")
        ids = [x[0] for x in c.fetchall()]
    con.commit()
    for ident in ids:
        try:
            with con.cursor() as c:
                c.execute(f"select id_raiz, escopo, ambiente, resultado, copia_de_antes, copia_de_depois, fim from {exe} "
                          "where id = %s and estado_gravado_em is null for update", (ident,))
                linha = c.fetchone()
                if linha:
                    id_raiz, escopo, ambiente, resultado, antes, depois, fim = linha
                    if resultado == "aplicado" and depois is not None:
                        levar(c, t, ident, id_raiz, escopo, ambiente, json.loads(antes), json.loads(depois), fim, dono, fonte)
                    c.execute(f"update {exe} set estado_gravado_em = utc_timestamp(6) where id = %s", (ident,))
                    total += 1
            con.commit()
        except BaseException:
            con.rollback()
            raise
    return total


def levar(c, t, ident, id_raiz, escopo, ambiente, antes, depois, fim, dono, fonte):
    gravar_raiz(c, t, id_raiz, depois, escopo, ambiente, dono, fim, fonte)
    tab = herdada(t, ESPERADO)
    c.execute(f"select count(*) from {tab} where id_raiz = %s", (id_raiz,))
    velho = comparaveis(t, antes) if c.fetchone()[0] else {}
    novo = comparaveis(t, depois)
    for chave, campos in novo.items():
        mudou = {k: v for k, v in campos.items() if chave not in velho or velho[chave].get(k) != v}
        gravar_esperado(c, t, escopo, id_raiz, chave, mudou, ident, fim)
    for chave in set(velho) - set(novo):
        c.execute(f"delete from {tab} where tabela = %s and id_recurso = %s", chave)
    if not novo:
        c.execute(f"delete from {tab} where id_raiz = %s", (id_raiz,))


def registrar(con, t, arquivo, ambiente="tst"):
    """Carrega um registro gravado em arquivo pelo role, como fazem os testes."""
    r = json.loads(pathlib.Path(arquivo).read_text())
    hora = datetime.datetime.fromisoformat   # o role grava em UTC, sem fuso
    escopo = "/".join(r["id_recurso"].lower().split("/")[:3])
    with con.cursor() as c:
        c.execute(f"insert ignore into {herdada(t, EXECUCOES)} (id, capacidade, ambiente, escopo, id_raiz, solicitante, informado_por, inicio, fim, "
                  "resultado, motivo, entradas, mudancas, copia_de_antes, copia_de_depois) values (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                  (r["execucao"], r["capacidade"], ambiente, escopo, r["id_recurso"].lower(), r["solicitante"], r["informado_por"] or None,
                   hora(r["inicio"]), hora(r["fim"]), r["resultado"], r["motivo"] or None, J(r["entradas"]), J(r["mudancas"]), J(r["antes"]),
                   J(r["depois"]) if r.get("depois") is not None else None))
    con.commit()
    return r


def destravar(con, ident, motivo):
    for t in tecnologias():
        with con.cursor() as c:
            n = c.execute(f"update {herdada(t, EXECUCOES)} set resultado = 'interrompido', motivo = %s, fim = utc_timestamp(6) "
                          "where id = %s and resultado = 'em_andamento'", (motivo, ident))
        con.commit()
        if n:
            return True
    return False


def main():
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("acao", choices=["ddl", "criar", "atualizar", "publicar", "publicadas", "usuarios", "destravar"])
    a.add_argument("id", nargs="?")
    a.add_argument("--conferir", action="store_true")
    a.add_argument("--motivo")
    args = a.parse_args()
    if args.acao == "ddl":
        esperados, pasta = arquivos_ddl(), AQUI / "ddl"
        if args.conferir:
            ruins = [n for n, sql in esperados.items() if not (pasta / n).exists() or (pasta / n).read_text() != sql]
            ruins += [p.name for p in pasta.glob("*.sql") if p.name not in esperados]
            print(f"SQL diferente das definições: {ruins}" if ruins else f"{len(esperados)} arquivos conferidos")
            return bool(ruins)
        for n, sql in esperados.items():
            (pasta / n).write_text(sql)
        print(f"{len(esperados)} arquivos escritos em banco/ddl")
        return 0
    nome = nome_do_banco()
    if args.acao == "criar":
        con = conectar()
        criar(con, nome)
        with con.cursor() as c:
            c.execute("select table_type, count(*) from information_schema.tables where table_schema = %s group by 1", (nome,))
            print(nome, {k: v for k, v in c.fetchall()})
    elif args.acao == "atualizar":
        novas, faltam = atualizar(conectar(nome), nome)
        print(f"{len(novas)} tabelas novas", *novas, sep="\n  ")
        if faltam:
            sys.exit("Campo novo em tabela que já existe precisa de uma migração escrita por uma pessoa: " + ", ".join(faltam))
    elif args.acao == "publicar":
        publicadas = json.load(sys.stdin)
        publicar(conectar(nome), publicadas)
        print(f"{len(publicadas)} publicações no catálogo")
    elif args.acao == "publicadas":
        with conectar(nome).cursor() as c:
            c.execute("select dominio, tecnologia, capacidade, contrato from tb_base__catalogo_publicacoes")
            print(json.dumps({"/".join(x[:3]): json.loads(x[3]) for x in c.fetchall()}, ensure_ascii=False))
    elif args.acao == "usuarios":
        usuarios(conectar(), nome, {u: os.environ.get(v) or segredo(v) for u, v in (
            ("consulta", "MYSQL_CONSULTA_SENHA"), ("portal", "MYSQL_PORTAL_SENHA"),
            ("execucao", "MYSQL_EXECUCAO_SENHA"), ("coletor", "MYSQL_COLETOR_SENHA"))})
        print("usuários prontos: consulta, portal, execucao e coletor")
    else:
        if not args.id or not args.motivo:
            a.error("destravar pede o ID da execução e --motivo")
        if not destravar(conectar(nome), args.id, args.motivo):
            sys.exit("Nenhuma execução em andamento com esse ID")
        print("Execução fechada como interrompida")
    return 0


if __name__ == "__main__":
    sys.exit(main())
