"""Pedidos feitos pelo portal, no MySQL. O estado dos recursos continua no banco de estado (ADR 0002)."""
import json

import pymysql

TABELA = """
create table if not exists pedidos (
  id int unsigned auto_increment primary key,
  capacidade varchar(200) not null,
  solicitante varchar(80) not null,
  informado_por varchar(80) not null default '',
  entradas json not null,
  fluxo_awx int unsigned null,
  estado varchar(20) not null default 'enviando',
  erro varchar(500) not null default '',
  criado_em timestamp not null default current_timestamp,
  atualizado_em timestamp not null default current_timestamp on update current_timestamp,
  index por_estado (estado)
) character set utf8mb4"""


class Banco:
    def __init__(self, senha, host="mysql"):
        self.acesso = dict(host=host, user="portal", password=senha, database="portal", charset="utf8mb4",
                           autocommit=True, connect_timeout=5, cursorclass=pymysql.cursors.DictCursor)

    def rodar(self, sql, *valores):
        con = pymysql.connect(**self.acesso)
        try:
            with con.cursor() as c:
                c.execute(sql, valores)
                return c.fetchall() if c.description else c.lastrowid
        finally:
            con.close()

    def preparar(self):
        self.rodar(TABELA)

    def criar(self, capacidade, solicitante, informado_por, entradas):
        return self.rodar("insert into pedidos (capacidade, solicitante, informado_por, entradas) values (%s, %s, %s, %s)",
                          capacidade, solicitante, informado_por, json.dumps(entradas, ensure_ascii=False))

    def enviado(self, ident, fluxo):
        self.rodar("update pedidos set fluxo_awx = %s, estado = 'andando' where id = %s", fluxo, ident)

    def mudar(self, ident, estado, erro=""):
        self.rodar("update pedidos set estado = %s, erro = %s where id = %s", estado, erro[:500], ident)

    def um(self, ident):
        achados = self.rodar("select * from pedidos where id = %s", ident)
        if achados:
            achados[0]["entradas"] = json.loads(achados[0]["entradas"])
        return achados[0] if achados else None

    def ultimos(self):
        return self.rodar("select * from pedidos order by id desc limit 100")
