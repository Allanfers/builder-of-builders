#!/usr/bin/env python3
"""Deixa o AWX pronto para o piloto, a partir dos contratos. Pode rodar de novo: só ajusta o que falta.

Cria projeto, inventário, imagem de execução, dois job templates (simular e executar) e, para cada
capacidade que já tem role, um fluxo: simular, aprovar e executar. Também cria o usuário do portal,
que pede execuções e não consegue aprovar.
"""
import argparse
import base64
import datetime
import json
import pathlib
import time
import urllib.error
import urllib.parse
import urllib.request

import yaml

RAIZ = pathlib.Path(__file__).resolve().parents[2]
SEGREDOS = RAIZ / "plataforma/.local/segredos.env"
REPOSITORIO = "https://github.com/Allanfers/builder-of-builders.git"
PROJETO = "/runner/project/ansible-redes"

POD = {
    "apiVersion": "v1", "kind": "Pod", "metadata": {"namespace": "awx"},
    "spec": {
        "serviceAccountName": "default", "automountServiceAccountToken": False,
        "securityContext": {"runAsUser": 1000},
        # Sobe antes do role e cai junto com o pod. Os roles só aceitam simulador em 127.0.0.1.
        "initContainers": [{
            "name": "encaminhador", "image": "cortex-simulador:local", "imagePullPolicy": "Never",
            "args": ["encaminhar.py"], "restartPolicy": "Always",
            "startupProbe": {"exec": {"command": ["python", "-c", "import socket; socket.create_connection(('127.0.0.1', 18080), 1)"]},
                             "periodSeconds": 1, "failureThreshold": 30},
            "resources": {"requests": {"cpu": "10m", "memory": "16Mi"}, "limits": {"memory": "64Mi"}}}],
        "containers": [{
            "name": "worker", "image": "cortex-execucao:local", "imagePullPolicy": "Never",
            "args": ["ansible-runner", "worker", "--private-data-dir=/runner"],
            "resources": {"requests": {"cpu": "100m", "memory": "128Mi"}, "limits": {"memory": "768Mi"}}}]}}


class Awx:
    def __init__(self, url, usuario, senha):
        self.url = url
        self.cabecalhos = {"Authorization": "Basic " + base64.b64encode(f"{usuario}:{senha}".encode()).decode(),
                           "Content-Type": "application/json"}

    def chamar(self, metodo, caminho, corpo=None):
        pedido = urllib.request.Request(self.url + "/api/v2/" + caminho, method=metodo, headers=self.cabecalhos,
                                        data=None if corpo is None else json.dumps(corpo).encode())
        try:
            with urllib.request.urlopen(pedido, timeout=60) as r:
                texto = r.read()
                return json.loads(texto) if texto else {}
        except urllib.error.HTTPError as exc:
            raise SystemExit(f"{metodo} {caminho}: {exc.code} {exc.read().decode()[:600]}") from None

    def achar(self, tipo, **filtro):
        achados = self.chamar("GET", f"{tipo}/?{urllib.parse.urlencode(filtro)}")["results"]
        return achados[0] if achados else None

    def garantir(self, tipo, chave, **campos):
        atual = self.achar(tipo, **chave)
        if atual:
            return self.chamar("PATCH", f"{tipo}/{atual['id']}/", campos)
        return self.chamar("POST", f"{tipo}/", {**chave, **campos})

    def ligar(self, caminho, ident):
        """Associa dois objetos. Repetir não duplica."""
        self.chamar("POST", caminho, {"id": ident})

    def esperar(self, tipo, ident, o_que):
        for _ in range(60):
            r = self.chamar("GET", f"{tipo}/{ident}/")
            if r["status"] in ("successful", "failed", "error", "canceled"):
                if r["status"] != "successful":
                    raise SystemExit(f"{o_que}: {r['status']}. {r.get('result_traceback') or r.get('result_stdout', '')[-1500:]}")
                return
            time.sleep(3)
        raise SystemExit(f"{o_que}: não terminou em 3 minutos")


def capacidades():
    """Contratos cujo role existe no repositório Ansible."""
    for p in sorted((RAIZ / "cortex/2-tecnologias").glob("*/*/capacidades/*/contract.yaml")):
        c = yaml.safe_load(p.read_text())
        if (RAIZ / "ansible-redes/roles" / c["execucao"]["role"]).is_dir():
            yield c


def fluxo(awx, c, simular, executar, org):
    nome = f"{c['dominio']} / {c['tecnologia']} / {c['nome']}"
    f = awx.garantir("workflow_job_templates", {"name": nome}, organization=org, description=c["descricao"][:500],
                     ask_variables_on_launch=True, allow_simultaneous=False, extra_vars=json.dumps({"capacidade": c["nome"]}))
    nos = {n["identifier"]: n["id"] for n in
           awx.chamar("GET", f"workflow_job_templates/{f['id']}/workflow_nodes/?page_size=50")["results"]}

    def no(ident, modelo=None):
        if ident not in nos:
            corpo = {"identifier": ident}
            if modelo:
                corpo["unified_job_template"] = modelo
            nos[ident] = awx.chamar("POST", f"workflow_job_templates/{f['id']}/workflow_nodes/", corpo)["id"]
            if not modelo:
                awx.chamar("POST", f"workflow_job_template_nodes/{nos[ident]}/create_approval_template/",
                           {"name": f"Aprovar {c['nome']}", "timeout": 86400,
                            "description": "Veja na simulação o que vai mudar antes de aprovar."})
        return nos[ident]

    passos = [no("simular", simular), no("aprovar"), no("executar", executar)]   # o schema só aceita aprovação humana
    for a, b in zip(passos, passos[1:]):
        awx.ligar(f"workflow_job_template_nodes/{a}/success_nodes/", b)
    return f


def esperar_awx(awx):
    """Pronto é quando o nó de tarefas dá sinal depois de agora. Antes disso o AWX responde, mas recusa execuções."""
    agora = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")
    print("Esperando o AWX. Na primeira vez leva uns 10 minutos; depois, uns 2.", flush=True)
    for _ in range(240):
        try:
            nos = awx.chamar("GET", "instances/?node_type=control")["results"]
            if any(n["node_state"] == "ready" and n["capacity"] and (n["last_seen"] or "") > agora for n in nos):
                return
        except (OSError, ValueError, KeyError, SystemExit):
            pass   # ainda subindo ou migrando o banco
        time.sleep(5)
    raise SystemExit("O AWX não ficou pronto em 20 minutos. Veja: plataforma/plataforma.sh estado")


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--url", default="http://127.0.0.1:8081")
    p.add_argument("--ramo", default="plataforma-local")
    p.add_argument("--so-esperar", action="store_true", help="só espera o AWX aceitar execuções")
    a = p.parse_args()
    segredos = dict(linha.split("=", 1) for linha in SEGREDOS.read_text().split())
    awx = Awx(a.url, "admin", segredos["AWX_ADMIN_SENHA"])
    if a.so_esperar:
        return esperar_awx(awx)

    awx.chamar("PATCH", "settings/jobs/", {"AWX_TASK_ENV": {
        "ANSIBLE_ROLES_PATH": PROJETO + "/roles", "ANSIBLE_FILTER_PLUGINS": PROJETO + "/plugins/filter"}})
    awx.chamar("PATCH", "settings/system/", {"INSIGHTS_TRACKING_STATE": False})
    org = awx.garantir("organizations", {"name": "Córtex"})["id"]
    imagem = awx.garantir("execution_environments", {"name": "Córtex"}, image="cortex-execucao:local", pull="never", organization=org)["id"]
    grupo = awx.garantir("instance_groups", {"name": "cortex"}, is_container_group=True, max_concurrent_jobs=1,
                         pod_spec_override=yaml.safe_dump(POD, sort_keys=False))["id"]

    projeto = awx.garantir("projects", {"name": "Córtex"}, organization=org, scm_type="git", scm_url=REPOSITORIO,
                           scm_branch=a.ramo, scm_update_on_launch=False)["id"]
    awx.esperar("project_updates", awx.chamar("POST", f"projects/{projeto}/update/")["project_update"], "Baixar o projeto")
    print("projeto atualizado do ramo", a.ramo)

    inventario = awx.garantir("inventories", {"name": "Piloto"}, organization=org)["id"]
    awx.ligar(f"inventories/{inventario}/instance_groups/", grupo)
    fonte = awx.garantir("inventory_sources", {"name": "Repositório", "inventory": inventario}, source="scm", source_project=projeto,
                         source_path="ansible-redes/inventario/piloto.yml", overwrite=True, overwrite_vars=True,
                         execution_environment=imagem)["id"]
    awx.esperar("inventory_updates", awx.chamar("POST", f"inventory_sources/{fonte}/update/")["inventory_update"], "Ler o inventário")
    print("inventário lido")

    comum = "azure_app_gateway_comum_"
    variaveis = json.dumps({comum + "transporte": "simulado", comum + "endereco_simulador": "http://127.0.0.1:18080",
                            comum + "espera_segundos": 1})
    # A senha do banco fica cifrada no AWX e chega ao role só como variável de ambiente.
    campos = [{"id": n, "label": n, "type": "string", "secret": n == "senha"} for n in ("host", "porta", "nome", "usuario", "senha")]
    tipo = awx.garantir("credential_types", {"name": "Banco do córtex"}, kind="cloud", inputs={"fields": campos},
                        injectors={"env": {f"CORTEX_BANCO_{n.upper()}": "{{ %s }}" % n for n in ("host", "porta", "nome", "usuario", "senha")}})["id"]
    banco = awx.garantir("credentials", {"name": "Banco de estado"}, organization=org, credential_type=tipo, inputs={
        "host": "cortex-mysql", "porta": "3306", "nome": "cortex_tst", "usuario": "execucao", "senha": segredos["MYSQL_EXECUCAO_SENHA"]})["id"]
    modelos = {}
    for nome, tipo in (("Simular", "check"), ("Executar", "run")):
        m = awx.garantir("job_templates", {"name": f"{nome} app-gateway"}, job_type=tipo, organization=org, project=projeto,
                         inventory=inventario, playbook="ansible-redes/playbooks/azure_app_gateway.yml", execution_environment=imagem,
                         ask_variables_on_launch=True, extra_vars=variaveis)
        awx.ligar(f"job_templates/{m['id']}/instance_groups/", grupo)
        if banco not in [x["id"] for x in m["summary_fields"]["credentials"]]:
            awx.ligar(f"job_templates/{m['id']}/credentials/", banco)
        modelos[nome] = m

    portal = awx.garantir("users", {"username": "portal"}, password=segredos["AWX_PORTAL_SENHA"], is_superuser=False)["id"]

    def papel(objeto, nome):
        awx.ligar(f"users/{portal}/roles/", objeto["summary_fields"]["object_roles"][nome]["id"])

    for m in modelos.values():
        papel(m, "read_role")
    total = 0
    for c in capacidades():
        f = fluxo(awx, c, modelos["Simular"]["id"], modelos["Executar"]["id"], org)
        papel(f, "execute_role")
        total += 1
    print(total, "fluxos prontos")


if __name__ == "__main__":
    main()
