#!/usr/bin/env python3
"""Percorre o ciclo inteiro no gateway simulado: definição, role, banco, histórico e drift.

Usa um banco só dele, o cortex_ci, recriado a cada vez. Cada passo confere o próprio resultado e para no primeiro erro.
"""
import copy
import datetime
import json
import pathlib
import sys
import tempfile
import threading
import urllib.error
import urllib.request

import pymysql

AQUI = pathlib.Path(__file__).resolve().parent
ANSIBLE = AQUI.parent / "ansible-redes"
sys.path[:0] = [str(AQUI), str(ANSIBLE / "tests/e2e"), str(ANSIBLE / "tests")]

import cortex_banco as banco  # noqa: E402
import registro as servico  # noqa: E402
import rodar  # noqa: E402
from casos import G, NOVO, URL  # noqa: E402
from simulador import arm  # noqa: E402

T = "tb_azure__app_gateway"
ESCOPO = f"/subscriptions/{arm.SUB}"


def passo(texto):
    print(f"- {texto}", flush=True)


def main():
    t = next(x for x in banco.tecnologias() if x["nome"] == "app-gateway")
    con = banco.conectar()
    banco.criar(con, "cortex_ci", recriar=True)
    registro = pathlib.Path(tempfile.mkdtemp(prefix="registro-"))

    def um(sql, *valores):
        con.commit()
        with con.cursor() as c:
            c.execute(sql, valores)
            linha = c.fetchone()
            return linha[0] if linha and len(linha) == 1 else linha

    def recusado(sql, *valores):
        try:
            with con.cursor() as c:
                c.execute(sql, valores)
        except pymysql.MySQLError:
            return True
        finally:
            con.rollback()
        return False

    with rodar.Bancada(registro) as b:
        rid = f"{arm.RG}/applicationGateways/{G}"
        nuvem = lambda: [b.nuvem.ler(r["id"]) for r in list(b.nuvem.recursos.values())]
        coletar = lambda escopo=ESCOPO, recursos=None: banco.coletar(con, t, escopo, nuvem() if recursos is None else recursos, "tst", t["dono"], "simulador")
        levar = lambda: banco.aplicar_execucoes(con, t, t["dono"], "simulador")

        def executar(cap, entradas, espera):
            # O relógio do teste pode empatar com o da coleta anterior; o arquivo mais novo é o desta execução.
            rc, _, saida = b.rodar(cap, entradas)
            r = banco.registrar(con, t, max(registro.glob("*.json"), key=lambda p: p.stat().st_mtime_ns))
            assert r["resultado"] == espera and (rc == 0) == (espera in ("aplicado", "sem_mudanca")), saida
            assert levar() == 1
            return r

        assert coletar() == []
        assert banco.adotar(con, t, ESCOPO, nuvem()[0]) and not banco.adotar(con, t, ESCOPO, nuvem()[0])
        assert coletar() == []
        total = um(f"select count(*) from {T}__rec_listeners")
        assert total == 3 and um(f"select status_drift from {T}") == "sem_drift"
        passo(f"Coleta inicial: 1 gateway e {total} listeners no banco, sem drift")

        # Um desvio que já existia não pode sumir porque outra mudança foi aplicada no mesmo gateway.
        p = b.nuvem.recursos[rid.lower()]["properties"]
        p["backendHttpSettingsCollection"][0]["properties"]["requestTimeout"] = 5
        assert [x[1:] for x in coletar()] == [("cfg-comum", "alterado", "tempo_limite")]
        r = executar("adicionar-url", URL, "aplicado")
        assert [x[1:] for x in coletar()] == [("cfg-comum", "alterado", "tempo_limite")]
        linha = um(f"""select l.hosts->>'$[0]', p.enderecos->>'$[0].ipAddress', c.porta from {T}__rec_regras r
                       join {T}__rec_listeners l on lower(r.listener) = l.id_recurso
                       join {T}__rec_backend_pools p on lower(r.backend_pool) = p.id_recurso
                       join {T}__rec_configuracoes_http c on lower(r.configuracao_http) = c.id_recurso
                       where json_contains(l.hosts, json_quote(%s))""", NOVO)
        assert linha == (NOVO, URL["ip_backend"], URL["porta_backend"]), linha
        assert um(f"select solicitante, informado_por from {T}__base_execucoes where id = %s", r["execucao"]) == ("pessoa.ficticia", "time.ficticio")
        passo(f"adicionar-url pelo Ansible: {NOVO} no banco, e o desvio que já existia no gateway continua à vista")

        b.nuvem.recursos[rid.lower()]["properties"]["backendHttpSettingsCollection"][0]["properties"]["requestTimeout"] = 30
        assert coletar() == [] and um(f"select count(*) from {T}__base_drift_desvios where resolvido_em is null") == 0
        passo("Mudança desfeita por fora: desvio encerrado, com data")

        executar("adicionar-url", {**URL, "ip_backend": "10.20.3.12"}, "recusado")
        passo("Pedido conflitante recusado, e a recusa ficou registrada")

        b.nuvem.falhas = ["terminar_em_erro"]
        executar("remover-url", {"gateway": G, "host": NOVO}, "desfeito")
        assert coletar() == []
        passo("remover-url com falha na plataforma: desfeita, sem drift")

        p = b.nuvem.recursos[rid.lower()]["properties"]
        p["probes"].append({"id": f"{rid}/probes/prb-manual", "name": "prb-manual", "properties": {
            "protocol": "Http", "path": "/", "interval": 30, "timeout": 30, "unhealthyThreshold": 3}})
        assert [x[1:3] for x in coletar()] == [("prb-manual", "criado_por_fora")]
        p["probes"].pop()
        assert coletar() == []
        passo("Item criado por fora: achado e encerrado quando saiu")

        # Blast radius: uma assinatura não mexe na outra, e leitura ruim não muda nada.
        outra, vizinho = "/subscriptions/11111111-1111-1111-1111-111111111111", copy.deepcopy(nuvem()[0])
        vizinho = json.loads(json.dumps(vizinho).replace(arm.SUB, outra.rsplit("/", 1)[1]))
        assert coletar(outra, [vizinho]) == [] and coletar() == []
        ativos = lambda: um(f"select count(*) from {T} where removido_em is null")
        assert ativos() == 2
        for recursos in ([], [vizinho]):
            try:
                coletar(ESCOPO, recursos)
                raise AssertionError("aceitou leitura que não dá para confiar")
            except banco.LeituraSuspeita:
                pass
        assert ativos() == 2 and um(f"select count(*) from {T}__base_drift_desvios where resolvido_em is null") == 0
        passo("Duas assinaturas separadas; leitura vazia ou de outra assinatura é recusada e nada muda")

        # Trava: só uma execução aberta por gateway, e a coleta não toca em gateway no meio de uma mudança.
        abrir = (f"insert into {T}__base_execucoes (id, capacidade, ambiente, escopo, id_raiz, solicitante, inicio, resultado, entradas, mudancas, copia_de_antes) "
                 "values (%s, 'remover-url', 'tst', %s, %s, 'teste', utc_timestamp(6), 'em_andamento', '{}', '[]', '{}')")
        with con.cursor() as c:
            c.execute(abrir, ("aberta-1", ESCOPO, rid.lower()))
            con.commit()
        assert recusado(abrir, "aberta-2", ESCOPO, rid.lower()), "duas execuções abertas no mesmo gateway"
        with con.cursor() as c:
            c.execute(abrir, ("aberta-3", outra, vizinho["id"].lower()))
        con.rollback()
        p["backendHttpSettingsCollection"][0]["properties"]["requestTimeout"] = 5
        assert coletar() == [], "coletou um gateway no meio de uma mudança"
        p["backendHttpSettingsCollection"][0]["properties"]["requestTimeout"] = 30
        assert banco.destravar(con, "aberta-1", "teste") and levar() == 1 and coletar() == []
        passo("Segunda execução no mesmo gateway é recusada, em outro é aceita, e a coleta espera a mudança acabar")

        lido_antes = datetime.datetime(2020, 1, 1)
        velho = nuvem()
        executar("remover-url", {"gateway": G, "host": NOVO}, "aplicado")
        assert banco.coletar(con, t, ESCOPO, velho, "tst", t["dono"], "simulador", lido_antes) == [], "leitura velha virou drift"
        assert coletar() == []
        assert um(f"select count(*) from {T}__rec_listeners where json_contains(hosts, json_quote(%s)) and removido_em is null and id_raiz = %s", NOVO, rid.lower()) == 0
        acoes = um(f"select group_concat(acao order by id) from {T}__base_historico where tabela = '{T}__rec_listeners' "
                   "and id_recurso like '%%app-exemplo%%' and id_raiz = %s", rid.lower())
        assert acoes == "criado,removido", acoes
        passo("remover-url pelo Ansible: o endereço foi marcado como removido, e o histórico guarda a entrada e a saída")

        # O mesmo caminho da plataforma: o role fala com o serviço, e o serviço grava no banco.
        chave = "chave-so-deste-teste"
        http = servico.servidor("cortex_ci", chave, ("127.0.0.1", 0))
        threading.Thread(target=http.serve_forever, daemon=True).start()
        url = f"http://127.0.0.1:{http.server_port}"
        pelo_servico = {"registro_em": "servico", "registro_url": url, "registro_chave": chave}
        http2 = {"gateway": G, "acao": "desligar"}
        rc, _, saida = b.rodar("ligar-ou-desligar-http2", http2, **{**pelo_servico, "registro_chave": "errada"})
        assert rc and "Chave inválida" in saida and b.nuvem.recursos[rid.lower()]["properties"]["enableHttp2"], saida
        with con.cursor() as c:
            c.execute(abrir, ("aberta-4", ESCOPO, rid.lower()))
        con.commit()
        rc, _, saida = b.rodar("ligar-ou-desligar-http2", http2, **pelo_servico)
        assert rc and "Já existe uma execução em andamento" in saida and b.nuvem.recursos[rid.lower()]["properties"]["enableHttp2"], saida
        assert banco.destravar(con, "aberta-4", "teste") and levar() == 1
        rc, _, saida = b.rodar("ligar-ou-desligar-http2", http2, **pelo_servico)
        assert rc == 0 and levar() == 1 and coletar() == [], saida
        assert um(f"select http2 from {T} where id_recurso = %s", rid.lower()) == 0
        for corpo, codigo in ((b"{}", 422), (b"[]", 422), (b"x", 422)):
            try:
                urllib.request.urlopen(urllib.request.Request(url + "/execucoes", corpo, {"Authorization": "Bearer " + chave}), timeout=10)
                raise AssertionError("o serviço aceitou pedido malformado")
            except urllib.error.HTTPError as exc:
                assert exc.code == codigo
        http.shutdown()
        passo("Registro pelo serviço: sem chave ou com o gateway travado nada muda; aceito, o HTTP/2 desligado chega ao banco sem drift")

        novas, faltam = banco.atualizar(con, "cortex_ci")
        assert (novas, faltam) == ([], []), (novas, faltam)
        with con.cursor() as c:
            c.execute("drop table tb_base__catalogo_publicacoes")
        novas, faltam = banco.atualizar(con, "cortex_ci")
        assert (novas, faltam) == (["tb_base__catalogo_publicacoes"], [])
        passo("Atualização do banco: cria só a tabela que falta e não toca nas outras")

        for sql in (f"update {T}__base_historico set acao = 'criado' limit 1", f"delete from {T}__base_historico limit 1",
                    f"delete from {T}__base_execucoes limit 1", f"update {T}__base_execucoes set solicitante = 'outro' limit 1"):
            assert recusado(sql), "aceitou " + sql
        passo("Histórico e execução terminada recusam alteração e exclusão, até do administrador")

    n = um("select count(*) from vw_base__execucoes"), um("select count(*) from vw_azure__historico")
    print(f"Ciclo completo: {n[0]} execuções e {n[1]} mudanças no histórico")


if __name__ == "__main__":
    main()
