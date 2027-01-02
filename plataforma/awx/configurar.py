#!/usr/bin/env python3
"""Publica as capacidades no AWX, a partir do que está no GitHub. Pode rodar de novo: só ajusta o que falta.

  configurar.py                                       a base e todas as capacidades com role
  configurar.py --so azure/app-gateway/remover-url    só esta, e as já publicadas cujo contrato mudou

Cada capacidade ganha um job template e um workflow. As etapas do workflow vêm de cortex/0-base/fluxos.yaml, e é de lá
que sai a GMUD. Lê tudo da mesma versão que o AWX baixou, e nunca dos arquivos desta máquina: o que não foi aceito no ramo
publicado não entra. Com --saida, grava o que publicou, para o catálogo que o portal lê.
"""
import argparse
import base64
import concurrent.futures
import datetime
import json
import pathlib
import subprocess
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


class Versao:
    """Os arquivos de um commit."""
    def __init__(self, commit, ramo):
        self.commit = commit
        self.git("fetch", "-q", "origin", ramo)
        self.nomes = self.git("ls-tree", "-r", "--name-only", commit).splitlines()

    def git(self, *args):
        return subprocess.run(["git", *args], cwd=RAIZ, check=True, capture_output=True, text=True).stdout

    def yaml(self, nome):
        return yaml.safe_load(self.git("show", f"{self.commit}:{nome}"))

    def capacidades(self):
        """Contratos cujo role também está nesta versão."""
        roles = {n.split("/")[2] for n in self.nomes if n.startswith("ansible-redes/roles/") and n.endswith("/tasks/main.yml")}
        achadas = {}
        for n in self.nomes:
            if n.startswith("cortex/2-tecnologias/") and n.endswith("/contract.yaml"):
                c = self.yaml(n)
                if c["execucao"]["role"] in roles:
                    achadas[chave(c)] = c
        return achadas

    def fluxos(self):
        return {f["nome"]: f["etapas"] for f in self.yaml("cortex/0-base/fluxos.yaml")["fluxos"]}


def chave(c):
    return f"{c['dominio']}/{c['tecnologia']}/{c['nome']}"


def workflow(awx, c, etapas, modelo, comuns, org):
    """Monta as etapas em sequência. Se o fluxo mudou, refaz as ligações."""
    f = awx.garantir("workflow_job_templates", {"name": chave(c).replace("/", " / ")}, organization=org, description=c["descricao"][:500],
                     ask_variables_on_launch=True, allow_simultaneous=False, extra_vars=json.dumps({"capacidade": c["nome"]}))
    base = f"workflow_job_templates/{f['id']}/workflow_nodes/"
    nos = {n["identifier"]: n for n in awx.chamar("GET", base + "?page_size=50")["results"]}
    for velho in set(nos) - {e["nome"] for e in etapas}:
        awx.chamar("DELETE", f"workflow_job_template_nodes/{nos.pop(velho)['id']}/")
    comum = f"{c['dominio']}_{c['tecnologia']}_comum_".replace("-", "_")
    for e in etapas:
        if e["tipo"] == "capacidade":
            # Duas travas na simulação: a variável e o --check, que quem pede não consegue trocar.
            corpo = {"unified_job_template": modelo, "job_type": "check" if e["dry_run"] else "run", "extra_data": {comum + "dry_run": e["dry_run"]}}
        elif e["tipo"] == "comum":
            corpo = {"unified_job_template": comuns[e["playbook"]]}
        else:
            corpo = {}
        if e["nome"] not in nos:
            nos[e["nome"]] = awx.chamar("POST", base, {"identifier": e["nome"], **corpo})
            if e["tipo"] == "aprovacao":
                awx.chamar("POST", f"workflow_job_template_nodes/{nos[e['nome']]['id']}/create_approval_template/",
                           {"name": f"Aprovar {c['nome']}", "timeout": 86400, "description": "Veja no dry run o que vai mudar antes de aprovar."})
        elif corpo:
            awx.chamar("PATCH", f"workflow_job_template_nodes/{nos[e['nome']]['id']}/", corpo)
    ordem = [nos[e["nome"]] for e in etapas]
    for no, seguinte in zip(ordem, [*ordem[1:], None]):
        certo = {seguinte["id"]} if seguinte else set()
        ligar = f"workflow_job_template_nodes/{no['id']}/success_nodes/"
        for sobra in set(no.get("success_nodes", [])) - certo:
            awx.chamar("POST", ligar, {"id": sobra, "disassociate": True})
        for falta in certo - set(no.get("success_nodes", [])):
            awx.ligar(ligar, falta)
    return f


def papel(awx, usuario, objeto, nome):
    awx.ligar(f"users/{usuario}/roles/", objeto["summary_fields"]["object_roles"][nome]["id"])


def publicar(awx, c, etapas, comuns, fixos):
    """O job template e o workflow de uma capacidade."""
    tec = f"{c['dominio']}_{c['tecnologia']}".replace("-", "_")
    variaveis = {"capacidade": c["nome"], tec + "_comum_transporte": "simulado", tec + "_comum_endereco_simulador": "http://127.0.0.1:18080",
                 tec + "_comum_espera_segundos": 1}
    m = modelo_de_job(awx, chave(c).replace("/", " / "), f"ansible-redes/playbooks/{tec}.yml", c["descricao"][:500], variaveis, fixos)
    f = workflow(awx, c, etapas[c["execucao"]["fluxo"]], m["id"], comuns, fixos["org"])
    papel(awx, fixos["portal"], f, "execute_role")
    return m["id"], f["id"]


def modelo_de_job(awx, nome, playbook, descricao, variaveis, fixos, credencial=True):
    # Sozinho, o job só simula. Quem executa é o workflow, que troca o tipo na última etapa.
    m = awx.garantir("job_templates", {"name": nome}, job_type="check", organization=fixos["org"], project=fixos["projeto"],
                     inventory=fixos["inventario"], playbook=playbook, description=descricao, execution_environment=fixos["imagem"],
                     ask_variables_on_launch=True, ask_job_type_on_launch=True, allow_simultaneous=True, extra_vars=json.dumps(variaveis))
    awx.ligar(f"job_templates/{m['id']}/instance_groups/", fixos["grupo"])
    if credencial and fixos["registro"] not in [x["id"] for x in m["summary_fields"]["credentials"]]:
        awx.ligar(f"job_templates/{m['id']}/credentials/", fixos["registro"])
    papel(awx, fixos["portal"], m, "read_role")
    return m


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


def base(awx, ramo, segredos):
    """O que todas as capacidades usam."""
    awx.chamar("PATCH", "settings/jobs/", {"AWX_TASK_ENV": {
        "ANSIBLE_ROLES_PATH": PROJETO + "/roles", "ANSIBLE_FILTER_PLUGINS": PROJETO + "/plugins/filter"}})
    awx.chamar("PATCH", "settings/system/", {"INSIGHTS_TRACKING_STATE": False})
    org = awx.garantir("organizations", {"name": "Córtex"})["id"]
    imagem = awx.garantir("execution_environments", {"name": "Córtex"}, image="cortex-execucao:local", pull="never", organization=org)["id"]
    grupo = awx.garantir("instance_groups", {"name": "cortex"}, is_container_group=True, max_concurrent_jobs=1,
                         pod_spec_override=yaml.safe_dump(POD, sort_keys=False))["id"]
    projeto = awx.garantir("projects", {"name": "Córtex"}, organization=org, scm_type="git", scm_url=REPOSITORIO,
                           scm_branch=ramo, scm_update_on_launch=False)["id"]
    inventario = awx.garantir("inventories", {"name": "Piloto"}, organization=org)["id"]
    awx.ligar(f"inventories/{inventario}/instance_groups/", grupo)
    # A chave do serviço de registro fica cifrada no AWX e chega ao role só como variável de ambiente.
    campos = [{"id": n, "label": n, "type": "string", "secret": n == "chave"} for n in ("url", "chave")]
    tipo = awx.garantir("credential_types", {"name": "Registro do córtex"}, kind="cloud", inputs={"fields": campos},
                        injectors={"env": {f"CORTEX_REGISTRO_{n.upper()}": "{{ %s }}" % n for n in ("url", "chave")}})["id"]
    registro = awx.garantir("credentials", {"name": "Registro de execuções"}, organization=org, credential_type=tipo, inputs={
        "url": "http://cortex-registro:8000", "chave": segredos["REGISTRO_CHAVE"]})["id"]
    portal = awx.garantir("users", {"username": "portal"}, password=segredos["AWX_PORTAL_SENHA"], is_superuser=False)["id"]
    return {"org": org, "imagem": imagem, "grupo": grupo, "projeto": projeto, "inventario": inventario, "registro": registro, "portal": portal}


def atualizar_projeto(awx, projeto):
    awx.esperar("project_updates", awx.chamar("POST", f"projects/{projeto}/update/")["project_update"], "Baixar o projeto")
    return awx.chamar("GET", f"projects/{projeto}/")["scm_revision"]


def atualizar_inventario(awx, fixos):
    fonte = awx.garantir("inventory_sources", {"name": "Repositório", "inventory": fixos["inventario"]}, source="scm", source_project=fixos["projeto"],
                         source_path="ansible-redes/inventario/piloto.yml", overwrite=True, overwrite_vars=True,
                         execution_environment=fixos["imagem"])["id"]
    awx.esperar("inventory_updates", awx.chamar("POST", f"inventory_sources/{fonte}/update/")["inventory_update"], "Ler o inventário")


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--url", default="http://127.0.0.1:8081")
    p.add_argument("--ramo", default="plataforma-local")
    p.add_argument("--so", help="publica só esta capacidade, no formato dominio/tecnologia/capacidade")
    p.add_argument("--publicadas", type=pathlib.Path, help="o que já está no catálogo, para republicar o que mudou")
    p.add_argument("--saida", type=pathlib.Path, help="onde gravar o que foi publicado")
    p.add_argument("--so-esperar", action="store_true", help="só espera o AWX aceitar execuções")
    a = p.parse_args()
    segredos = dict(linha.split("=", 1) for linha in SEGREDOS.read_text().split())
    awx = Awx(a.url, "admin", segredos["AWX_ADMIN_SENHA"])
    if a.so_esperar:
        return esperar_awx(awx)

    fixos = base(awx, a.ramo, segredos)
    versao = Versao(atualizar_projeto(awx, fixos["projeto"]), a.ramo)
    print(f"AWX na versão {versao.commit[:8]} do ramo {a.ramo}", flush=True)
    todas, fluxos = versao.capacidades(), versao.fluxos()
    escolhidas = list(todas)
    if a.so:
        if a.so not in todas:
            raise SystemExit(f"{a.so} não tem contrato e role no ramo {a.ramo} do GitHub. O pull request já foi aceito?")
        # O AWX passa a usar a versão nova para todas. Quem mudou junto precisa ir ao portal também.
        antes = json.loads(a.publicadas.read_text()) if a.publicadas else {}
        escolhidas = [a.so, *(k for k, c in antes.items() if k != a.so and k in todas and todas[k] != c)]
    else:
        atualizar_inventario(awx, fixos)

    comuns = {}
    for etapas in fluxos.values():
        for e in etapas:
            if e["tipo"] == "comum" and e["playbook"] not in comuns:
                comuns[e["playbook"]] = modelo_de_job(awx, e["playbook"].replace("_", "-"), f"ansible-redes/playbooks/{e['playbook']}.yml",
                                                      "Compartilhado por todos os workflows", {}, fixos, credencial=False)["id"]
    feitas = []
    with concurrent.futures.ThreadPoolExecutor(3) as ex:
        for k, (modelo, fluxo) in zip(escolhidas, ex.map(lambda k: publicar(awx, todas[k], fluxos, comuns, fixos), escolhidas)):
            c = todas[k]
            feitas.append({"dominio": c["dominio"], "tecnologia": c["tecnologia"], "capacidade": c["nome"], "versao": versao.commit,
                           "contrato": c, "modelo_awx": modelo, "fluxo_awx": fluxo})
            print("no AWX:", k, flush=True)
    if a.saida:
        a.saida.write_text(json.dumps(feitas, ensure_ascii=False))
    print(len(feitas), "capacidades com job template e workflow")


if __name__ == "__main__":
    main()
