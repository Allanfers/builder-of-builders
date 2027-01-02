"""Pedidos feitos pelo portal e consulta aos recursos, no banco de estado. O portal só grava na tabela dele."""
import json
import os

import pymysql

class Banco:
    def __init__(self, senha, host="mysql"):
        self.acesso = dict(host=host, user="portal", password=senha, database=os.environ.get("MYSQL_BANCO", "cortex_tst"), charset="utf8mb4",
                           autocommit=True, connect_timeout=5, cursorclass=pymysql.cursors.DictCursor)

    def rodar(self, sql, *valores):
        con = pymysql.connect(**self.acesso)
        try:
            with con.cursor() as c:
                c.execute(sql, valores)
                return c.fetchall() if c.description else c.lastrowid
        finally:
            con.close()

    def gateways(self, contrato):
        """Nomes dos recursos principais que o banco conhece, para sugerir no formulário."""
        tabela = f"tb_{contrato['dominio']}__{contrato['tecnologia']}".replace("-", "_")
        return [x["nome"] for x in self.rodar(f"select nome from {tabela} where removido_em is null order by nome")]

    def publicadas(self):
        linhas = self.rodar("select contrato, fluxo_awx, versao from tb_base__catalogo_publicacoes")
        return [{**x, "contrato": json.loads(x["contrato"])} for x in linhas]

    def pendentes(self):
        """Pedidos parados na aprovação, pela última situação conhecida."""
        return self.rodar("select id, capacidade from tb_portal__pedidos where estado = 'aprovar' order by id desc")

    def comprovadas(self):
        return {x["capacidade"] for x in self.rodar("select distinct capacidade from tb_portal__pedidos where estado = 'concluido'")}

    def abertos(self):
        return self.rodar("select * from tb_portal__pedidos where estado in ('enviando', 'andando', 'aprovar') order by id desc limit 20")

    def criar(self, capacidade, solicitante, informado_por, entradas):
        return self.rodar("insert into tb_portal__pedidos (capacidade, solicitante, informado_por, entradas) values (%s, %s, %s, %s)",
                          capacidade, solicitante, informado_por, json.dumps(entradas, ensure_ascii=False))

    def enviado(self, ident, fluxo):
        self.rodar("update tb_portal__pedidos set fluxo_awx = %s, estado = 'andando' where id = %s", fluxo, ident)

    def mudar(self, ident, estado, erro=""):
        self.rodar("update tb_portal__pedidos set estado = %s, erro = %s where id = %s", estado, erro[:500], ident)

    def um(self, ident):
        achados = self.rodar("select * from tb_portal__pedidos where id = %s", ident)
        if achados:
            achados[0]["entradas"] = json.loads(achados[0]["entradas"])
        return achados[0] if achados else None

    def ultimos(self):
        return self.rodar("select * from tb_portal__pedidos order by id desc limit 100")
