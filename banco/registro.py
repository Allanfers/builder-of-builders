#!/usr/bin/env python3
"""Recebe o registro de cada execução e grava no banco de estado. Os roles falam com ele por HTTP.

O Ansible não traz módulo de MySQL e o time não usa pacotes de fora nos playbooks. Por isso a biblioteca fica aqui.
  POST /execucoes          abre a execução, ou grava uma já terminada. 409 se o recurso já tem outra aberta
  POST /execucoes/fechar   fecha a execução aberta
"""
import hmac
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pymysql

import cortex_banco as banco

CAMPOS = ("id", "capacidade", "ambiente", "escopo", "id_raiz", "solicitante", "informado_por", "trabalho_awx", "inicio",
          "resultado", "motivo", "entradas", "mudancas", "copia_de_antes")
LIMITE = 20 * 1024 * 1024


class Recusa(Exception):
    def __init__(self, codigo, texto):
        super().__init__(texto)
        self.codigo = codigo


def tabela(d):
    for t in banco.tecnologias():
        if (t["dominio"], t["nome"]) == (d.get("dominio"), d.get("tecnologia")):
            return banco.herdada(t, banco.EXECUCOES)
    raise Recusa(422, "Tecnologia desconhecida.")


def rodar(nome, sql, valores):
    con = banco.conectar(nome)
    try:
        with con.cursor() as c:
            n = c.execute(sql, valores)
        con.commit()
        return n
    finally:
        con.close()


def abrir(nome, d):
    faltam = [c for c in CAMPOS if c not in d]
    if faltam:
        raise Recusa(422, f"Faltam campos: {', '.join(faltam)}.")
    linha = {c: json.dumps(d[c], ensure_ascii=False) if c in ("entradas", "mudancas", "copia_de_antes") else d[c] for c in CAMPOS}
    for c in ("informado_por", "trabalho_awx", "motivo"):
        linha[c] = linha[c] or None
    linha["inicio"] = str(linha["inicio"]).removesuffix("+00:00").removesuffix("Z")
    try:
        rodar(nome, f"insert into {tabela(d)} ({', '.join(CAMPOS)}, fim) values ({', '.join(['%s'] * len(CAMPOS))}, "
                    "if(%s = 'em_andamento', null, utc_timestamp(6)))", [*linha.values(), d["resultado"]])
    except pymysql.err.IntegrityError as exc:
        if "uma_por_raiz" in str(exc):
            raise Recusa(409, "Já existe uma execução em andamento neste recurso.") from None
        raise
    return 201


def fechar(nome, d):
    depois = json.dumps(d.get("copia_de_depois"), ensure_ascii=False) if d.get("resultado") == "aplicado" else None
    n = rodar(nome, f"update {tabela(d)} set resultado = %s, motivo = %s, copia_de_depois = %s, fim = utc_timestamp(6) "
                    "where id = %s and resultado = 'em_andamento'", (d.get("resultado"), d.get("motivo") or None, depois, d.get("id")))
    if n != 1:
        raise Recusa(404, "Não há execução em andamento com esse ID.")
    return 200


def servidor(nome, chave, endereco=("0.0.0.0", 8000)):
    if len(chave) < 16:
        sys.exit("Falta REGISTRO_CHAVE, com ao menos 16 caracteres")

    class Pedido(BaseHTTPRequestHandler):
        def responde(self, codigo, corpo):
            texto = json.dumps(corpo, ensure_ascii=False).encode()
            self.send_response(codigo)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(texto)))
            self.end_headers()
            self.wfile.write(texto)

        def do_GET(self):
            self.responde(200 if self.path == "/saude" else 404, {})

        def do_POST(self):
            try:
                if not hmac.compare_digest(self.headers.get("Authorization", "").encode(), f"Bearer {chave}".encode()):
                    raise Recusa(401, "Chave inválida.")
                acao = {"/execucoes": abrir, "/execucoes/fechar": fechar}.get(self.path)
                tamanho = int(self.headers.get("Content-Length") or 0)
                if not acao or not 0 < tamanho <= LIMITE:
                    raise Recusa(404 if not acao else 413, "Pedido não reconhecido.")
                d = json.loads(self.rfile.read(tamanho))
                if not isinstance(d, dict):
                    raise Recusa(422, "O corpo precisa ser um objeto.")
                codigo = acao(nome, d)
                print(self.path, d["id"], d["resultado"], codigo, flush=True)
                self.responde(codigo, {"id": d["id"]})
            except Recusa as exc:
                self.responde(exc.codigo, {"erro": str(exc)})
            except ValueError:
                self.responde(422, {"erro": "O corpo não é um JSON válido."})
            except pymysql.MySQLError as exc:
                print("banco recusou:", exc, flush=True)
                self.responde(503 if isinstance(exc, pymysql.err.OperationalError) else 422, {"erro": "O banco de estado recusou o registro."})

        def log_message(self, *a):
            pass

    return ThreadingHTTPServer(endereco, Pedido)


if __name__ == "__main__":
    servidor(banco.nome_do_banco(), os.environ.get("REGISTRO_CHAVE", "")).serve_forever()
