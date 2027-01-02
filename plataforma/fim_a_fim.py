#!/usr/bin/env python3
"""Testa a plataforma ligada, do formulário ao simulador. Deixa o gateway como encontrou.

Publica uma URL e depois a remove, sempre com aprovação. Ao mesmo tempo, recusa um pedido e envia
outro que a pré-checagem precisa barrar.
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


def publicar_e_remover():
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


def recusar():
    p = pedir("ajustar-escala", minimo="2", maximo="10")
    esperar(p, "aprovar")
    decidir("ajustar-escala", "deny")
    assert "Não rodou" in esperar(p, "recusado"), "executou mesmo recusado"


def barrar():
    p = pedir("adicionar-servidor", backend_pool="pool-loja", endereco="10.20.1.999")
    assert "Por que falhou" in esperar(p, "falhou"), "a tela não mostra o motivo"


if __name__ == "__main__":
    inicio, ruins = time.time(), 0
    with concurrent.futures.ThreadPoolExecutor() as ex:
        for f, nome in {ex.submit(t): t.__name__ for t in (publicar_e_remover, recusar, barrar)}.items():
            try:
                f.result()
                print("ok    ", nome)
            except Exception as exc:
                ruins += 1
                print("FALHOU", nome, type(exc).__name__, str(exc)[:1500])
    print(f"{time.time() - inicio:.0f}s")
    sys.exit(bool(ruins))
