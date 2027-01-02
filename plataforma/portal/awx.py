"""Fala com o AWX pelo usuário portal, que pede execuções e não aprova."""
import httpx

ETAPAS = {"simular": "Simulação", "aprovar": "Aprovação", "executar": "Execução"}
SITUACAO = {"successful": "concluida", "failed": "falhou", "error": "falhou", "canceled": "falhou",
            "new": "andando", "pending": "andando", "waiting": "andando", "running": "andando"}


class Awx:
    def __init__(self, url, senha):
        self.http = httpx.Client(base_url=url + "/api/v2/", auth=("portal", senha), timeout=20)

    def _ler(self, caminho, **q):
        r = self.http.get(caminho, params=q)
        r.raise_for_status()
        return r.json()

    def pedir(self, contrato, variaveis):
        nome = f"{contrato['dominio']} / {contrato['tecnologia']} / {contrato['nome']}"
        achados = self._ler("workflow_job_templates/", name=nome)["results"]
        if not achados:
            raise LookupError("Esta capacidade ainda não está no AWX. Rode plataforma.sh configurar.")
        r = self.http.post(f"workflow_job_templates/{achados[0]['id']}/launch/", json={"extra_vars": variaveis})
        r.raise_for_status()
        return r.json()["workflow_job"]

    def acompanhar(self, fluxo):
        """Situação do fluxo e das três etapas."""
        geral = self._ler(f"workflow_jobs/{fluxo}/")
        nos = {n["identifier"]: n for n in self._ler(f"workflow_jobs/{fluxo}/workflow_nodes/")["results"]}
        etapas = []
        for ident, titulo in ETAPAS.items():
            no = nos.get(ident, {})
            trabalho = no.get("summary_fields", {}).get("job") or {}
            estado = SITUACAO.get(trabalho.get("status"), "esperando")
            if ident == "aprovar" and estado == "andando":
                estado = "aprovar"
            elif ident == "aprovar" and estado == "falhou":
                estado = "recusada"
            elif estado == "esperando" and geral["status"] in ("successful", "failed", "error", "canceled"):
                estado = "nao_rodou"
            etapas.append({"nome": titulo, "estado": estado, "trabalho": trabalho.get("id"), "ident": ident})
        return {"estado": resumo(geral["status"], etapas), "etapas": etapas}

    def resultado(self, trabalho):
        """O que a execução disse que muda e, se falhou, por quê."""
        saida = {"mudancas": [], "motivo": "", "avisos": [], "falhas": []}
        eventos = self._ler(f"jobs/{trabalho}/job_events/", event__in="runner_on_ok,runner_on_failed,runner_item_on_failed", page_size=200)["results"]
        for e in eventos:
            res = (e.get("event_data") or {}).get("res") or {}
            if e["event"] == "runner_on_ok":
                if e["task"] == "Mostrar a mudança" and isinstance(res.get("msg"), dict):
                    saida.update({k: res["msg"].get(k) or saida[k] for k in ("mudancas", "motivo", "avisos")})
            elif isinstance(res.get("msg"), str) and res["msg"] not in (*saida["falhas"], "One or more items failed"):
                saida["falhas"].append(res["msg"])
        return saida


def resumo(status, etapas):
    if status == "successful":
        return "concluido"
    if any(e["estado"] == "recusada" for e in etapas):
        return "recusado"
    if status in ("failed", "error", "canceled"):
        return "falhou"
    return "aprovar" if any(e["estado"] == "aprovar" for e in etapas) else "andando"
