#!/usr/bin/env python3
"""Banco de estado do piloto, montado a partir das definições do córtex.

  cortex_banco.py ddl               escreve banco/ddl/*.sql a partir dos technology.yaml
  cortex_banco.py ddl --conferir    falha se o SQL gravado difere das definições
  cortex_banco.py criar             recria o schema no banco local e carrega o catálogo
"""
import argparse
import datetime
import json
import os
import pathlib
import sys

import psycopg2
import psycopg2.extras
import yaml

AQUI = pathlib.Path(__file__).resolve().parent
CORTEX = AQUI.parent / "cortex"
DSN = os.environ.get("CORTEX_DSN", "host=127.0.0.1 port=55432 dbname=cortex user=cortex")
TIPOS = {"texto": "text", "numero": "bigint", "booleano": "boolean", "data_hora": "timestamptz",
         "lista": "jsonb", "objeto": "jsonb", "referencia": "text"}
LEITOR = getattr(yaml, "CSafeLoader", yaml.SafeLoader)


def ler(p):
    return yaml.load(pathlib.Path(p).read_text(), Loader=LEITOR)


def tecnologias():
    for p in sorted((CORTEX / "2-tecnologias").glob("*/*/technology.yaml")):
        yield ler(p)


def texto_sql(t):
    return "'" + t.replace("'", "''") + "'"


# DDL ------------------------------------------------------------------------
def coluna_base(c):
    # Com `valores`, o campo guarda uma das opções, e não uma lista delas
    linha = f"  {c['nome']} {'text' if 'valores' in c else TIPOS[c['tipo']]} not null"
    if c["nome"] == "id_recurso":
        linha += " primary key"
    if "valores" in c:
        linha += f" check ({c['nome']} in ({', '.join(texto_sql(v) for v in c['valores'])}))"
    return linha


def tabela(t, item, pai, base):
    nome = item["tabela"]
    linhas = [coluna_base(c) for c in base["campos"]]
    if pai:
        linhas.append(f"  id_recurso_pai text not null references {pai} on delete cascade")
    for c in item["campos_proprios"]:
        linhas.append(f"  {c['nome']} {TIPOS[c['tipo']]}{' not null' if c['obrigatorio'] else ''}")
    linhas += ["  foreign key (dominio, tecnologia) references catalogo_tecnologias",
               f"  constraint {nome}_so_dela check (dominio = {texto_sql(t['dominio'])} and tecnologia = {texto_sql(t['nome'])})",
               f"  constraint {nome}_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')"]
    sql = f"create table {nome} (\n" + ",\n".join(linhas) + "\n);\n"
    if pai:
        sql += f"create index {nome}_pai on {nome} (id_recurso_pai);\n"
    sql += f"create trigger {nome}_historico after insert or update or delete on {nome}\n  for each row execute function gravar_historico();\n"
    sql += f"comment on table {nome} is {texto_sql(item.get('descricao', t['descricao']))};\n"
    for c in item["campos_proprios"]:
        sql += f"comment on column {nome}.{c['nome']} is {texto_sql(c['descricao'] + '. Fonte: ' + c['fonte']['nome'] + ' ' + c['fonte']['campo'])};\n"
    return sql


def ddl(t, base):
    aviso = "-- Gerado de technology.yaml por cortex_banco.py. Não edite: mude a definição e gere de novo.\n\n"
    principal = t["modelo"]
    partes = [tabela(t, principal, None, base)] + [tabela(t, s, principal["tabela"], base) for s in t["sub_recursos"]]
    return aviso + "\n".join(partes)


def arquivos_ddl():
    base = ler(CORTEX / "0-base/campos-obrigatorios.yaml")
    return {f"{t['dominio']}_{t['nome']}.sql".replace("-", "_"): ddl(t, base) for t in tecnologias()}


# Banco ------------------------------------------------------------------------
def conectar():
    con = psycopg2.connect(DSN)
    psycopg2.extras.register_default_jsonb(con)
    return con


def criar(con):
    """Recria tudo. Só para o banco local do piloto."""
    if con.info.host not in ("127.0.0.1", "localhost") or con.info.dbname != "cortex":
        sys.exit("Recusado: criar apaga o schema e só roda no banco local do piloto.")
    with con, con.cursor() as c:
        c.execute("drop schema public cascade; create schema public")
        c.execute((AQUI / "nucleo.sql").read_text())
        for p in sorted((CORTEX / "1-dominios").glob("*/domain.yaml")):
            d = ler(p)
            c.execute("insert into catalogo_dominios values (%s,%s,%s,%s)", (d["nome"], d["tipo"], d["dono"], d["status"]))
            for t in d["tecnologias"]:
                c.execute("insert into catalogo_tecnologias values (%s,%s,%s,%s)", (d["nome"], t["nome"], t["status"], t["limite"]))
        for t in tecnologias():
            for x in t["capacidades"]:
                contrato = CORTEX / "2-tecnologias" / t["dominio"] / t["nome"] / "capacidades" / x["nome"] / "contract.yaml"
                role = ler(contrato)["execucao"]["role"] if contrato.exists() else None
                c.execute("insert into catalogo_capacidades values (%s,%s,%s,%s,%s,%s,%s)",
                          (t["dominio"], t["nome"], x["nome"], x["status"], x["tipo"], x["intencao"], role))
        for sql in arquivos_ddl().values():
            c.execute(sql)


def extrair(no, caminho):
    """Segue o `fonte.campo` do modelo dentro da resposta da API."""
    for parte in caminho.split("."):
        no = (no or {}).get(parte) if isinstance(no, dict) else None
    return no


def valor(campo, bruto):
    if campo["tipo"] == "referencia":
        return bruto.get("id") if isinstance(bruto, dict) else bruto
    if campo["tipo"] == "texto" and isinstance(bruto, dict):
        return bruto.get("name")   # sku é objeto na API e texto no modelo
    return bruto


def linhas(t, recurso):
    """Uma linha por recurso e sub-recurso, a partir da resposta da API e do modelo."""
    principal = t["modelo"]
    yield principal, recurso["id"].lower(), None, {c["nome"]: valor(c, extrair(recurso, c["fonte"]["campo"])) for c in principal["campos_proprios"]}
    for s in t["sub_recursos"]:
        colecao = s["campos_proprios"][0]["fonte"]["campo"].split("[]")[0]
        for item in extrair(recurso, colecao) or []:
            dados = {c["nome"]: valor(c, extrair(item, c["fonte"]["campo"].split("[].", 1)[1])) for c in s["campos_proprios"]}
            yield s, item["id"].lower(), recurso["id"].lower(), dados


def coletar(con, t, recursos, dono, agora=None):
    """Grava uma coleta completa da tecnologia e compara com o declarado. Devolve os desvios abertos."""
    agora = agora or datetime.datetime.now(datetime.timezone.utc)
    vistos, atual = {}, {}
    with con, con.cursor() as c:
        for recurso in recursos:
            for item, rid, pai, dados in linhas(t, recurso):
                vistos.setdefault(item["tabela"], set()).add(rid)
                atual[(item["tabela"], rid)] = {k: dados[k] for k in item["drift"]["comparar"]}
                tipos = {x["nome"]: x["tipo"] for x in item["campos_proprios"]}
                linha = {"id_recurso": rid, "dominio": t["dominio"], "tecnologia": t["nome"], "dono": dono, "origem": "configurado",
                         "coletado_de": "simulador", "visto_por_ultimo": agora, "status_drift": "nao_avaliado",
                         **{k: psycopg2.extras.Json(v) if tipos[k] in ("lista", "objeto") and v is not None else v for k, v in dados.items()}}
                if pai:
                    linha["id_recurso_pai"] = pai
                nomes = list(linha)
                c.execute(f"insert into {item['tabela']} ({', '.join(nomes)}) values ({', '.join(['%s'] * len(nomes))}) "
                          f"on conflict (id_recurso) do update set {', '.join(f'{n} = excluded.{n}' for n in nomes if n != 'id_recurso')}",
                          list(linha.values()))
        for item in t["sub_recursos"][::-1] + [t["modelo"]]:
            c.execute(f"delete from {item['tabela']} where not id_recurso = any(%s)", (list(vistos.get(item["tabela"], [])),))
        return comparar(c, t, atual, agora)


def comparar(c, t, atual, agora):
    tabelas = [i["tabela"] for i in [t["modelo"]] + t["sub_recursos"]]
    c.execute("select tabela, id_recurso, campo, valor from declarado where tabela = any(%s)", (tabelas,))
    declarado = {}
    for tab, rid, campo, v in c.fetchall():
        declarado.setdefault((tab, rid), {})[campo] = v
    achados = {}
    for chave, campos in declarado.items():
        if chave not in atual:
            achados[(*chave, None)] = ("removido", campos, None)
            continue
        for campo, v in campos.items():
            if atual[chave].get(campo) != v:
                achados[(*chave, campo)] = ("alterado", v, atual[chave].get(campo))
    for chave in atual:
        if declarado and chave not in declarado:
            achados[(*chave, None)] = ("criado_por_fora", None, atual[chave])
    c.execute("select id, tabela, id_recurso, campo from desvios where resolvido_em is null and tabela = any(%s)", (tabelas,))
    abertos = {(tab, rid, campo): i for i, tab, rid, campo in c.fetchall()}
    for chave, i in abertos.items():
        if chave not in achados:
            c.execute("update desvios set resolvido_em = %s where id = %s", (agora, i))
    for (tab, rid, campo), (tipo, d, e) in achados.items():
        if (tab, rid, campo) not in abertos:
            c.execute("insert into desvios (tabela, id_recurso, tipo, campo, declarado, encontrado, visto_em) values (%s,%s,%s,%s,%s,%s,%s)",
                      (tab, rid, tipo, campo, psycopg2.extras.Json(d), psycopg2.extras.Json(e), agora))
    com = {(tab, rid) for tab, rid, _ in achados}
    for tab, rid in atual:
        estado = "com_drift" if (tab, rid) in com else ("sem_drift" if (tab, rid) in declarado else "nao_avaliado")
        c.execute(f"update {tab} set status_drift = %s where id_recurso = %s", (estado, rid))
    return [(tab, rid.rsplit("/", 1)[-1], tipo, campo) for (tab, rid, campo), (tipo, _, _) in sorted(achados.items(), key=str)]


def declarar(con, t, recursos, execucao=None):
    """Marca o estado lido como o desejado. Usar só depois de uma execução conferida ou na carga inicial."""
    with con, con.cursor() as c:
        c.execute("delete from declarado where tabela = any(%s)", ([i["tabela"] for i in [t["modelo"]] + t["sub_recursos"]],))
        for recurso in recursos:
            for item, rid, _, dados in linhas(t, recurso):
                for campo in item["drift"]["comparar"]:
                    c.execute("insert into declarado (tabela, id_recurso, campo, valor, execucao) values (%s,%s,%s,%s,%s)",
                              (item["tabela"], rid, campo, psycopg2.extras.Json(dados[campo]), execucao))


def registrar(con, arquivo):
    """Carrega o JSON que o role grava em cada execução."""
    r = json.loads(pathlib.Path(arquivo).read_text())
    J = psycopg2.extras.Json
    with con, con.cursor() as c:
        c.execute("insert into execucoes values (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s) on conflict (id) do nothing",
                  (r["execucao"], r["dominio"], r["tecnologia"], r["capacidade"], r["id_recurso"], r["solicitante"], r["informado_por"] or None,
                   r["inicio"], r["fim"], r["resultado"], r["motivo"] or None, J(r["entradas"]), J(r["mudancas"]), J(r["antes"])))
    return r


def main():
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("acao", choices=["ddl", "criar"])
    a.add_argument("--conferir", action="store_true")
    args = a.parse_args()
    if args.acao == "criar":
        con = conectar()
        criar(con)
        with con.cursor() as c:
            c.execute("select count(*) from information_schema.tables where table_schema = 'public'")
            print(f"{c.fetchone()[0]} tabelas criadas")
        return 0
    esperados = arquivos_ddl()
    if args.conferir:
        ruins = [n for n, sql in esperados.items() if not (AQUI / "ddl" / n).exists() or (AQUI / "ddl" / n).read_text() != sql]
        ruins += [p.name for p in (AQUI / "ddl").glob("*.sql") if p.name not in esperados]
        print(f"SQL diferente das definições: {ruins}" if ruins else f"{len(esperados)} arquivos conferidos")
        return bool(ruins)
    for n, sql in esperados.items():
        (AQUI / "ddl" / n).write_text(sql)
    print(f"{len(esperados)} arquivos escritos em banco/ddl")
    return 0


if __name__ == "__main__":
    sys.exit(main())
