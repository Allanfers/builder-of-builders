#!/usr/bin/env python3
"""Testa a plataforma ligada, do formulário ao simulador. Deixa o gateway como encontrou.

Publica uma URL e depois a remove, sempre com aprovação. Ao mesmo tempo, recusa um pedido e envia
outro que a pré-checagem precisa barrar. No fim, confere o que ficou no banco de estado.
"""
import concurrent.futures
import json
import os
import pathlib
import re
import secrets
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).parent / "awx"))
from configurar import RAIZ, SEGREDOS, Awx  # noqa: E402

PORTAL, AWX, G = "http://127.0.0.1:8080", "http://127.0.0.1:8081", "agw-portal-tst-brs-001"
T = "tb_azure__app_gateway"
segredos = dict(x.split("=", 1) for x in SEGREDOS.read_text().split())
admin, portal = Awx(AWX, "admin", segredos["AWX_ADMIN_SENHA"]), Awx(AWX, "portal", segredos["AWX_PORTAL_SENHA"])


def pedir(cap, **entradas):
    dados = urllib.parse.urlencode({"gateway": G, "_solicitante": "teste.automatico", "_informado_por": "teste.automatico", **entradas}).encode()
    with urllib.request.urlopen(f"{PORTAL}/capacidades/azure/app-gateway/{cap}", dados, timeout=60) as r:
        return int(r.url.rsplit("/", 1)[1])


def tela(pedido):
    with urllib.request.urlopen(f"{PORTAL}/pedidos/{pedido}", timeout=60) as r:
        return r.read().decode()


def esperar(pedido, *estados):
    for _ in range(100):
        html = tela(pedido)
        estado = re.search(r'class="situacao (\w+)"', html)[1]
        if estado in estados:
            return html
        assert estado in ("andando", "enviando", "aprovar"), f"pedido {pedido} ficou {estado}\n" + re.sub(r"<[^>]+>|\s+", " ", html)
        time.sleep(3)
    raise AssertionError(f"pedido {pedido} não chegou a {estados}")


def livre(*caps):
    """Há pedido de uma pessoa esperando? O AWX enfileira os da mesma capacidade, e o teste não pode decidir por ela."""
    for cap in caps:
        assert not admin.achar("workflow_approvals", status="pending", name=f"Aprovar {cap}"), f"não rodou: decida antes o pedido de {cap} que espera aprovação"


def decidir(cap, acao):
    a = admin.achar("workflow_approvals", status="pending", name=f"Aprovar {cap}")
    try:
        urllib.request.urlopen(urllib.request.Request(f"{AWX}/api/v2/workflow_approvals/{a['id']}/approve/", b"{}", portal.cabecalhos), timeout=30)
        raise AssertionError("o usuário do portal conseguiu aprovar")
    except urllib.error.HTTPError as exc:
        assert exc.code in (403, 404), exc.code
    admin.chamar("POST", f"workflow_approvals/{a['id']}/{acao}/", {})


def trafego(host):
    url = f"http://127.0.0.1:8000/_trafego?gateway={G}&esquema=https&host={host}&caminho=/"
    saida = subprocess.run(["minikube", "-p", "cortex", "kubectl", "--", "-n", "awx", "exec", "deploy/cortex-simulador", "--", "python", "-c",
                            f"import urllib.request as u; print(u.urlopen('{url}').read().decode())"], capture_output=True, text=True, check=True,
                           env={**os.environ, "KUBECONFIG": str(RAIZ / "plataforma/.local/kubeconfig")})
    return json.loads(saida.stdout)["resultado"]


def banco(sql):
    saida = subprocess.run(["docker", "exec", "-e", "MYSQL_PWD", "cortex-mysql", "mysql", "-u", "consulta", "--default-character-set=utf8mb4",
                            "cortex_tst", "-N", "-B", "-e", sql],
                           capture_output=True, text=True, check=True, env={**os.environ, "MYSQL_PWD": segredos["MYSQL_CONSULTA_SENHA"]})
    return [x.split("\t") for x in saida.stdout.splitlines()]


def conferir_banco(host):
    """O coletor roda à parte, então espera até 90 segundos por ele."""
    for _ in range(30):
        execucoes = banco(f"select capacidade, resultado, estado_gravado_em is not null from {T}__base_execucoes where entradas like '%{host}%' order by inicio")
        if execucoes == [["adicionar-url", "aplicado", "1"], ["remover-url", "aplicado", "1"]]:
            break
        time.sleep(3)
    else:
        raise AssertionError(f"execuções no banco: {execucoes}")
    acoes = {x[0] for x in banco(f"select acao from {T}__base_historico where coalesce(depois, antes) like '%{host}%'")}
    assert {"criado", "removido"} <= acoes, f"histórico do host: {acoes}"


def todos_com_gmud():
    """Em todo workflow publicado, a GMUD vem antes de executar, e o job sozinho só simula."""
    fluxos = [f for f in admin.chamar("GET", "workflow_job_templates/?page_size=200")["results"] if " / " in f["name"]]
    assert fluxos
    for f in fluxos:
        nos = {n["identifier"]: n for n in admin.chamar("GET", f"workflow_job_templates/{f['id']}/workflow_nodes/?page_size=50")["results"]}
        ordem, no = [], next(n for n in nos.values() if n["identifier"] == "simular")
        while no:
            ordem.append(no["identifier"])
            no = next((n for n in nos.values() if n["id"] in no["success_nodes"]), None)
        assert ordem == ["simular", "gmud", "aprovar", "executar"], f"{f['name']}: {ordem}"
        modelos = {nos[i]["summary_fields"]["unified_job_template"]["name"] for i in ("simular", "executar")}
        assert modelos == {f["name"]} and nos["gmud"]["summary_fields"]["unified_job_template"]["name"] == "common-gmud", f["name"]
        assert admin.achar("job_templates", name=f["name"])["job_type"] == "check", f["name"]


def publicar_e_remover():
    livre("adicionar-url", "remover-url")
    host = f"teste-{secrets.token_hex(3)}.exemplo.com.br"
    p = pedir("adicionar-url", host=host, ip_backend="10.20.3.11", porta_backend="8080", certificado="cert-exemplo")
    assert host in esperar(p, "aprovar"), "a simulação não mostrou a mudança"
    assert trafego(host) == "sem_rota", "mudou antes da aprovação"
    decidir("adicionar-url", "approve")
    esperar(p, "concluido")
    assert trafego(host) == "encaminhado", "aprovado e não publicou"
    p = pedir("remover-url", host=host)
    esperar(p, "aprovar")
    decidir("remover-url", "approve")
    esperar(p, "concluido")
    assert trafego(host) == "sem_rota", "aprovado e não removeu"
    conferir_banco(host)


def recusar():
    livre("ligar-ou-desligar-http2")
    p = pedir("ligar-ou-desligar-http2", acao="desligar")
    html = esperar(p, "aprovar")
    assert "GMUD-SIMULADA-" in html, "chegou à aprovação sem GMUD"
    with urllib.request.urlopen(f"{PORTAL}/pedidos/{p}/dry-run.json", timeout=60) as r:
        d = json.load(r)
    assert d["dry_run"] is True and [m["campo"] for m in d["mudancas"]] == ["enableHttp2"], d
    decidir("ligar-ou-desligar-http2", "deny")
    assert "Não rodou" in esperar(p, "recusado"), "executou mesmo recusado"


def barrar():
    conta = f"select count(*) from {T}__base_execucoes where resultado = 'recusado' and motivo like '%10.20.1.999%'"
    antes = int(banco(conta)[0][0])
    p = pedir("adicionar-servidor", backend_pool="pool-loja", endereco="10.20.1.999")
    assert "Por que falhou" in esperar(p, "falhou"), "a tela não mostra o motivo"
    assert int(banco(conta)[0][0]) == antes + 1, "a recusa não ficou no banco"


if __name__ == "__main__":
    inicio, ruins = time.time(), 0
    with concurrent.futures.ThreadPoolExecutor() as ex:
        for f, nome in {ex.submit(t): t.__name__ for t in (todos_com_gmud, publicar_e_remover, recusar, barrar)}.items():
            try:
                f.result()
                print("ok    ", nome)
            except Exception as exc:
                ruins += 1
                print("FALHOU", nome, type(exc).__name__, str(exc)[:1500])
    print(f"{time.time() - inicio:.0f}s")
    sys.exit(bool(ruins))
