#!/usr/bin/env python3
"""Mantém o banco de estado em dia: leva cada execução terminada e, de tempos em tempos, lê o ambiente.

No piloto só lê o simulador. Ler a Azure de verdade pede outra fonte, com identidade só de leitura.
"""
import json
import os
import time
import urllib.request

import pymysql

import cortex_banco as banco

FONTE = os.environ["COLETOR_FONTE"]
ESCOPOS = os.environ["COLETOR_ESCOPOS"].split(",")
AMBIENTE = banco.nome_do_banco().removeprefix("cortex_")
INTERVALO = int(os.environ.get("COLETOR_INTERVALO", "60"))


def ler_gateways(escopo):
    """A leitura inteira do escopo, ou um erro. Nunca uma parte."""
    url = f"{FONTE}{escopo}/providers/Microsoft.Network/applicationGateways?api-version=2026-07-01"
    with urllib.request.urlopen(url, timeout=30) as r:
        d = json.load(r)
    if d.get("nextLink"):
        raise banco.LeituraSuspeita("a resposta veio em páginas, e o coletor ainda não as segue")
    return d["value"]


def coletar(con, t, primeira):
    for escopo in ESCOPOS:
        try:
            lido_em = banco.agora_utc()
            recursos = ler_gateways(escopo)
            if primeira:
                for r in recursos:
                    if banco.adotar_se_banco_vazio(con, t, escopo, r):
                        print("carga inicial:", r["name"], flush=True)
            desvios = banco.coletar(con, t, escopo, recursos, AMBIENTE, t["dono"], "simulador", lido_em)
            print(f"coleta: {len(recursos)} gateways, {len(desvios)} desvios", flush=True)
        except (OSError, ValueError, KeyError, banco.LeituraSuspeita) as exc:
            print(f"coleta de {escopo} ignorada, nada foi alterado: {exc}", flush=True)


def main():
    t = next(x for x in banco.tecnologias() if (x["dominio"], x["nome"]) == ("azure", "app-gateway"))
    ultima = None
    while True:
        try:
            con = banco.conectar(banco.nome_do_banco())
            try:
                n = banco.aplicar_execucoes(con, t, t["dono"], "execucao")
                if n:
                    print(f"{n} execuções levadas para o estado", flush=True)
                if n or ultima is None or time.monotonic() - ultima >= INTERVALO:
                    coletar(con, t, ultima is None)
                    ultima = time.monotonic()
            finally:
                con.close()
        except pymysql.MySQLError as exc:
            print("banco indisponível:", exc.args[0], flush=True)
        time.sleep(3)


if __name__ == "__main__":
    main()
