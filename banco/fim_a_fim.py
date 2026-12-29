#!/usr/bin/env python3
"""Percorre o ciclo inteiro no gateway simulado: definição, role, banco, histórico e drift.

Recria o banco local do piloto. Cada passo confere o próprio resultado e para no primeiro erro.
"""
import pathlib
import sys
import tempfile

AQUI = pathlib.Path(__file__).resolve().parent
ANSIBLE = AQUI.parent / "ansible-redes"
sys.path[:0] = [str(AQUI), str(ANSIBLE / "tests/e2e"), str(ANSIBLE / "tests")]

import cortex_banco as banco  # noqa: E402
import rodar  # noqa: E402
from casos import G, NOVO, URL  # noqa: E402
from simulador import arm  # noqa: E402


def passo(texto):
    print(f"- {texto}", flush=True)


def main():
    t = next(x for x in banco.tecnologias() if x["nome"] == "app-gateway")
    con = banco.conectar()
    banco.criar(con)
    registro = pathlib.Path(tempfile.mkdtemp(prefix="registro-"))

    def um(sql, *valores):
        with con, con.cursor() as c:
            c.execute(sql, valores)
            linha = c.fetchone()
            return linha[0] if linha and len(linha) == 1 else linha

    with rodar.Bancada(registro) as b:
        rid = f"{arm.RG}/applicationGateways/{G}"
        nuvem = lambda: [b.nuvem.ler(r["id"]) for r in list(b.nuvem.recursos.values())]
        coletar = lambda: banco.coletar(con, t, nuvem(), t["dono"])

        def executar(cap, entradas, espera):
            rc, _, saida = b.rodar(cap, entradas)
            r = banco.registrar(con, sorted(registro.glob("*.json"))[-1])
            assert r["resultado"] == espera and (rc == 0) == (espera in ("aplicado", "sem_mudanca")), saida
            if espera == "aplicado":
                banco.declarar(con, t, nuvem(), r["execucao"])
            return r

        assert coletar() == []
        banco.declarar(con, t, nuvem())
        assert coletar() == []
        total = um("select count(*) from azure_app_gateway_listeners")
        assert total == 3 and um("select status_drift from azure_app_gateway") == "sem_drift"
        passo(f"Coleta inicial: 1 gateway e {total} listeners no banco, sem drift")

        r = executar("adicionar-url", URL, "aplicado")
        assert coletar() == []
        linha = um("""select l.hosts->>0, p.enderecos->0->>'ipAddress', c.porta from azure_app_gateway_regras r
                      join azure_app_gateway_listeners l on lower(r.listener) = l.id_recurso
                      join azure_app_gateway_backend_pools p on lower(r.backend_pool) = p.id_recurso
                      join azure_app_gateway_configuracoes_http c on lower(r.configuracao_http) = c.id_recurso
                      where l.hosts ? %s""", NOVO)
        assert linha == (NOVO, URL["ip_backend"], URL["porta_backend"]), linha
        assert um("select solicitante, informado_por from execucoes where id = %s", r["execucao"]) == ("pessoa.ficticia", "time.ficticio")
        passo(f"adicionar-url pelo Ansible: {NOVO} no banco, ligado do listener ao servidor, com quem pediu e quem informou o IP")

        executar("adicionar-url", {**URL, "ip_backend": "10.20.3.12"}, "recusado")
        passo("Pedido conflitante recusado, e a recusa ficou registrada")

        b.nuvem.falhas = ["terminar_em_erro"]
        executar("remover-url", {"gateway": G, "host": NOVO}, "desfeito")
        assert coletar() == []
        passo("remover-url com falha na plataforma: desfeita, sem drift")

        p = b.nuvem.recursos[rid.lower()]["properties"]
        p["backendHttpSettingsCollection"][0]["properties"]["requestTimeout"] = 5
        p["probes"].append({"id": f"{rid}/probes/prb-manual", "name": "prb-manual", "properties": {
            "protocol": "Http", "path": "/", "interval": 30, "timeout": 30, "unhealthyThreshold": 3}})
        desvios = coletar()
        assert {(x[1], x[2]) for x in desvios} == {("cfg-comum", "alterado"), ("prb-manual", "criado_por_fora")}, desvios
        assert um("select status_drift from azure_app_gateway_configuracoes_http where nome = 'cfg-comum'") == "com_drift"
        passo("Mudança feita por fora: a coleta achou os 2 desvios, e só eles")

        p["backendHttpSettingsCollection"][0]["properties"]["requestTimeout"] = 30
        p["probes"].pop()
        assert coletar() == [] and um("select count(*) from desvios where resolvido_em is null") == 0
        passo("Mudança desfeita por fora: desvios encerrados, com data")

        executar("remover-url", {"gateway": G, "host": NOVO}, "aplicado")
        assert coletar() == [] and um("select count(*) from azure_app_gateway_listeners where hosts ? %s", NOVO) == 0
        acoes = um("select string_agg(acao, ',' order by id) from historico where tabela = 'azure_app_gateway_listeners' and id_recurso like '%%app-exemplo%%'")
        assert acoes == "insert,delete", acoes
        passo("remover-url pelo Ansible: o endereço saiu do banco e o histórico guarda a entrada e a saída")

    n = um("select count(*) from execucoes"), um("select count(*) from historico")
    print(f"Ciclo completo: {n[0]} execuções e {n[1]} mudanças no histórico")


if __name__ == "__main__":
    main()
