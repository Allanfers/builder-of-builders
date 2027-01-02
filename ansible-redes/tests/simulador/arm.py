"""Simulador local da API do Application Gateway, só para teste.

Imita o que importa para as capacidades: o PUT substitui o recurso, a gravação é assíncrona, referência
quebrada e prioridade repetida são recusadas, e a resposta traz campos a mais que a plataforma calcula.
Não é a Azure: o que passa aqui ainda precisa rodar em um gateway de teste.
"""
import base64
import copy
import datetime
import json
import re
import threading
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.serialization import pkcs7
from cryptography.x509.oid import NameOID

SUB = "00000000-0000-0000-0000-000000000000"
RG = f"/subscriptions/{SUB}/resourceGroups/rg-cortex-piloto-tst/providers/Microsoft.Network"
COFRE = "https://kv-cortex-tst.vault.azure.net/secrets/"
PADROES = {"httpListeners": {"hostNames": [], "requireServerNameIndication": False, "customErrorConfigurations": []},
           "backendHttpSettingsCollection": {"pickHostNameFromBackendAddress": False, "path": None},
           "probes": {"minServers": 0, "pickHostNameFromBackendHttpSettings": False, "match": {}}}


def certificado(nomes, dias=365):
    """Certificado público de mentira. A chave é descartada na hora."""
    chave = ec.generate_private_key(ec.SECP256R1())
    agora = datetime.datetime.now(datetime.timezone.utc)
    nome = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, nomes[0])])
    cert = (x509.CertificateBuilder().subject_name(nome).issuer_name(nome).public_key(chave.public_key())
            .serial_number(x509.random_serial_number()).not_valid_before(agora - datetime.timedelta(days=400))
            .not_valid_after(agora + datetime.timedelta(days=dias))
            .add_extension(x509.SubjectAlternativeName([x509.DNSName(n) for n in nomes]), False)
            .sign(chave, hashes.SHA256()))
    return base64.b64encode(pkcs7.serialize_certificates([cert], serialization.Encoding.DER)).decode()


class Recusa(Exception):
    pass


class Nuvem:
    def __init__(self, leituras_ate_terminar=1):
        self.recursos, self.pendentes, self.falhas = {}, {}, []
        self.certs = {}
        self.leituras = leituras_ate_terminar
        self.trava = threading.RLock()
        self.gravacoes = 0
        self.falhar_conferencia = False   # PATCH, DELETE e POST terminam com o recurso em erro

    def cert(self, ref):
        if ref not in self.certs:
            self.certs[ref] = certificado(["*.exemplo.com.br", "exemplo.com.br"])
        return self.certs[ref]

    def ler(self, rid):
        with self.trava:
            r = self.recursos.get(rid.lower())
            if r is None:
                return None
            falta = self.pendentes.get(rid.lower(), 0)
            if falta:
                self.pendentes[rid.lower()] = falta - 1
                if falta == 1:
                    r["properties"]["provisioningState"] = r.pop("_fim", "Succeeded")
                    if r.pop("_apagar", False):
                        del self.recursos[rid.lower()]
                        return None
            return {k: v for k, v in copy.deepcopy(r).items() if not k.startswith("_")}

    def gravar(self, rid, corpo, semear=False):
        with self.trava:
            falha = None if semear or not self.falhas else self.falhas.pop(0)
            if falha == "rejeitar":
                raise Recusa("InternalServerError: falha provocada pelo teste")
            antigo = self.recursos.get(rid.lower())
            if antigo and antigo["properties"]["provisioningState"] in ("Updating", "Creating", "Deleting"):
                raise Recusa("AnotherOperationInProgress")
            novo = copy.deepcopy(corpo)
            novo.update(id=rid, name=rid.rsplit("/", 1)[1], type="Microsoft.Network/applicationGateways")
            self.validar(novo)
            if falha == "estragar_outro":   # a plataforma terminou, mas mexeu no que não foi pedido
                novo["properties"]["backendHttpSettingsCollection"][0]["properties"]["requestTimeout"] = 7
            self.completar(novo, antigo)
            self.recursos[rid.lower()] = novo
            if semear:
                novo["properties"]["provisioningState"] = "Succeeded"
            else:
                self.gravacoes += 1
                self.andar(rid, "Failed" if falha == "terminar_em_erro" else "Succeeded", "Updating" if antigo else "Creating")
            return novo

    def andar(self, rid, fim, durante):
        r = self.recursos[rid.lower()]
        r["properties"]["provisioningState"] = durante
        r["_fim"] = fim
        self.pendentes[rid.lower()] = self.leituras + 1

    def completar(self, r, antigo):
        p = r["properties"]
        r["etag"] = f'W/"{uuid.uuid4()}"'
        p["operationalState"] = (antigo or {}).get("properties", {}).get("operationalState", "Running")
        p["resourceGuid"] = (antigo or {}).get("properties", {}).get("resourceGuid", str(uuid.uuid4()))
        for colecao, itens in p.items():
            for i in itens if isinstance(itens, list) else []:
                i["id"] = f"{r['id']}/{colecao}/{i['name']}"
                i["etag"] = r["etag"]
                i["properties"] = {**copy.deepcopy(PADROES.get(colecao, {})), **i["properties"], "provisioningState": "Succeeded"}
        for c in p.get("sslCertificates", []):
            if c["properties"].get("keyVaultSecretId"):
                c["properties"]["publicCertData"] = self.cert(c["properties"]["keyVaultSecretId"])
            elif antigo:
                velho = next((x for x in antigo["properties"]["sslCertificates"] if x["name"] == c["name"]), None)
                c["properties"]["publicCertData"] = velho["properties"]["publicCertData"]
        for red in p.get("redirectConfigurations", []):
            red["properties"]["requestRoutingRules"] = [{"id": x["id"]} for x in p["requestRoutingRules"]
                                                        if (x["properties"].get("redirectConfiguration") or {}).get("id") == red["id"]]

    @staticmethod
    def validar(r):
        p = r["properties"]
        ids = {f"{r['id']}/{c}/{i['name']}".lower() for c, itens in p.items() if isinstance(itens, list) for i in itens}

        def refs(no):
            if isinstance(no, dict):
                if set(no) == {"id"}:
                    yield no["id"]
                for v in no.values():
                    yield from refs(v)
            elif isinstance(no, list):
                for v in no:
                    yield from refs(v)

        for itens in p.values():
            for i in itens if isinstance(itens, list) else []:
                props = {k: v for k, v in i["properties"].items() if k != "requestRoutingRules"}
                for ref in refs(props):
                    if ref.lower().startswith(r["id"].lower() + "/") and ref.lower() not in ids:
                        raise Recusa(f"InvalidResourceReference: {i['name']} aponta para {ref}")
        for c, itens in p.items():
            nomes = [i["name"].lower() for i in itens] if isinstance(itens, list) else []
            if len(nomes) != len(set(nomes)):
                raise Recusa(f"DuplicateResourceName em {c}")
        regras = p.get("requestRoutingRules", [])
        prioridades = [x["properties"].get("priority") for x in regras]
        if len(prioridades) != len(set(prioridades)) or not all(isinstance(n, int) and 1 <= n <= 20000 for n in prioridades):
            raise Recusa("ApplicationGatewayRequestRoutingRulePriorityInvalid")
        com_regra = {x["properties"]["httpListener"]["id"].lower() for x in regras}
        listeners = p.get("httpListeners", [])
        if not listeners or {f"{r['id']}/httpListeners/{x['name']}".lower() for x in listeners} != com_regra:
            raise Recusa("ApplicationGatewayListenerWithoutRule")
        for x in listeners:
            if x["properties"]["protocol"] == "Https" and not x["properties"].get("sslCertificate"):
                raise Recusa("ApplicationGatewayHttpsListenerMustReferenceSslCert")
        for x in regras:
            q = x["properties"]
            basica = bool(q.get("redirectConfiguration")) != bool(q.get("backendAddressPool") and q.get("backendHttpSettings"))
            if (q["ruleType"] == "Basic") != basica or (q["ruleType"] == "PathBasedRouting") != bool(q.get("urlPathMap")):
                raise Recusa(f"ApplicationGatewayRuleInvalid: {x['name']}")
        for m in p.get("urlPathMaps", []):
            if not m["properties"].get("pathRules"):
                raise Recusa("ApplicationGatewayUrlPathMapPathRulesEmpty")

    def trafego(self, nome, esquema, host, caminho):
        """Decide para onde vai um acesso, pela ordem de prioridade das regras."""
        r = self.recursos[f"{RG}/applicationGateways/{nome}".lower()]
        p = r["properties"]
        nada = {"resultado": "sem_rota", "servidores": []}
        if p["operationalState"] != "Running":
            return nada

        def item(ref):
            colecao, n = ref["id"].rsplit("/", 2)[1:]
            return next(i for i in p[colecao] if i["name"].lower() == n.lower())["properties"]

        for regra in sorted(p["requestRoutingRules"], key=lambda x: x["properties"]["priority"]):
            q = regra["properties"]
            lst = item(q["httpListener"])
            nomes = lst["hostNames"] or ["*"]
            bate = any(re.fullmatch(re.escape(n).replace(r"\*", ".*"), host, re.I) for n in nomes)
            if lst["protocol"].lower() != esquema or not bate:
                continue
            if q.get("redirectConfiguration"):
                red = item(q["redirectConfiguration"])
                return {"resultado": "redirecionado", "servidores": [], "destino": red.get("targetUrl") or red["targetListener"]["id"]}
            pool = q.get("backendAddressPool")
            if q.get("urlPathMap"):
                mapa = item(q["urlPathMap"])
                pool = mapa["defaultBackendAddressPool"]
                for rota in mapa["pathRules"]:
                    if any(re.fullmatch(re.escape(c).replace(r"\*", ".*"), caminho, re.I) for c in rota["properties"]["paths"]):
                        pool = rota["properties"]["backendAddressPool"]
                        break
            servidores = [a.get("ipAddress") or a.get("fqdn") for a in item(pool)["backendAddresses"]]
            return {"resultado": "encaminhado", "servidores": sorted(servidores)} if servidores else nada
        return nada

    def saude(self, rid):
        p = self.recursos[rid.lower()]["properties"]
        pares = {(x["properties"]["backendAddressPool"]["id"], x["properties"]["backendHttpSettings"]["id"])
                 for x in p["requestRoutingRules"] if x["properties"].get("backendAddressPool")}
        pools = {f"{rid}/backendAddressPools/{i['name']}".lower(): i for i in p["backendAddressPools"]}
        return {"backendAddressPools": [{"backendAddressPool": {"id": a}, "backendHttpSettingsCollection": [
            {"backendHttpSettings": {"id": b}, "servers": [
                {"address": s.get("ipAddress") or s.get("fqdn"), "health": "Down" if (s.get("ipAddress") or "").endswith(".99") else "Up"}
                for s in pools[a.lower()]["properties"]["backendAddresses"]]}]} for a, b in sorted(pares)]}


def gateway_exemplo(nome, extra=0):
    """Um gateway que já publica dois endereços e compartilha itens entre eles."""
    rid = f"{RG}/applicationGateways/{nome}"
    ref = lambda c, n: {"id": f"{rid}/{c}/{n}"}
    it = lambda n, **p: {"name": n, "properties": p}
    corpo = {
        "location": "brazilsouth", "identity": {"type": "UserAssigned", "userAssignedIdentities": {
            f"/subscriptions/{SUB}/resourceGroups/rg-cortex-piloto-tst/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-agw-tst": {}}},
        "tags": {"ambiente": "tst", "sistema": "portal", "centro_de_custo": "cc-0000", "dono": "squad-conectividade-cloud", "criado_por": "cortex"},
        "properties": {
            "sku": {"name": "WAF_v2", "tier": "WAF_v2"}, "autoscaleConfiguration": {"minCapacity": 1, "maxCapacity": 3}, "enableHttp2": True,
            "sslPolicy": {"policyType": "Predefined", "policyName": "AppGwSslPolicy20170401S"},
            "gatewayIPConfigurations": [it("ip-gateway", subnet={"id": f"{RG}/virtualNetworks/vnet-portal-tst-brs-001/subnets/snet-agw"})],
            "frontendIPConfigurations": [it("ip-publico", privateIPAllocationMethod="Dynamic", publicIPAddress={"id": f"{RG}/publicIPAddresses/pip-agw-tst"})],
            "frontendPorts": [it("porta-80", port=80), it("porta-443", port=443)],
            "sslCertificates": [it("cert-exemplo", keyVaultSecretId=COFRE + "curinga-exemplo"), it("cert-antigo", keyVaultSecretId=COFRE + "vencido"),
                                it("cert-outro", keyVaultSecretId=COFRE + "outro-dominio")],
            "backendAddressPools": [it("pool-comum", backendAddresses=[{"ipAddress": "10.20.0.11"}, {"ipAddress": "10.20.0.12"}]),
                                    it("pool-loja", backendAddresses=[{"ipAddress": "10.20.1.11"}])],
            "backendHttpSettingsCollection": [
                it("cfg-comum", port=8080, protocol="Http", cookieBasedAffinity="Disabled", requestTimeout=30, probe=ref("probes", "prb-comum"),
                   connectionDraining={"enabled": True, "drainTimeoutInSec": 60}),
                it("cfg-loja", port=8081, protocol="Http", cookieBasedAffinity="Disabled", requestTimeout=30)],
            "probes": [it("prb-comum", protocol="Http", host="portal.exemplo.com.br", path="/saude", interval=30, timeout=30, unhealthyThreshold=3)],
            "httpListeners": [
                it("lst-portal", frontendIPConfiguration=ref("frontendIPConfigurations", "ip-publico"), frontendPort=ref("frontendPorts", "porta-443"),
                   protocol="Https", hostNames=["portal.exemplo.com.br"], requireServerNameIndication=True, sslCertificate=ref("sslCertificates", "cert-exemplo")),
                it("lst-loja", frontendIPConfiguration=ref("frontendIPConfigurations", "ip-publico"), frontendPort=ref("frontendPorts", "porta-443"),
                   protocol="Https", hostNames=["loja.exemplo.com.br"], requireServerNameIndication=True, sslCertificate=ref("sslCertificates", "cert-exemplo")),
                it("lst-curinga", frontendIPConfiguration=ref("frontendIPConfigurations", "ip-publico"), frontendPort=ref("frontendPorts", "porta-443"),
                   protocol="Https", hostNames=["*.interno.exemplo.com.br"], requireServerNameIndication=True, sslCertificate=ref("sslCertificates", "cert-exemplo"))],
            "requestRoutingRules": [
                it("rgr-portal", ruleType="Basic", priority=100, httpListener=ref("httpListeners", "lst-portal"),
                   backendAddressPool=ref("backendAddressPools", "pool-comum"), backendHttpSettings=ref("backendHttpSettingsCollection", "cfg-comum")),
                it("rgr-loja", ruleType="Basic", priority=110, httpListener=ref("httpListeners", "lst-loja"),
                   backendAddressPool=ref("backendAddressPools", "pool-loja"), backendHttpSettings=ref("backendHttpSettingsCollection", "cfg-loja")),
                it("rgr-curinga", ruleType="Basic", priority=5000, httpListener=ref("httpListeners", "lst-curinga"),
                   backendAddressPool=ref("backendAddressPools", "pool-comum"), backendHttpSettings=ref("backendHttpSettingsCollection", "cfg-comum"))],
            "urlPathMaps": [], "redirectConfigurations": [], "rewriteRuleSets": []}}
    return rid, corpo


def semear(nuvem, nome):
    nuvem.certs.setdefault(COFRE + "vencido", certificado(["*.exemplo.com.br"], dias=-10))
    nuvem.certs.setdefault(COFRE + "outro-dominio", certificado(["*.outro.com.br"]))
    rid, corpo = gateway_exemplo(nome)
    nuvem.gravar(rid, corpo, semear=True)
    return rid


def servidor(nuvem, porta=0, anfitriao="127.0.0.1"):
    class Pedido(BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass

        def responde(self, codigo, corpo=None):
            dados = json.dumps(corpo).encode() if corpo is not None else b""
            self.send_response(codigo)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(dados)))
            self.end_headers()
            self.wfile.write(dados)

        def trata(self):
            url = urlparse(self.path)
            tamanho = int(self.headers.get("Content-Length") or 0)
            corpo = json.loads(self.rfile.read(tamanho)) if tamanho else None
            q = {k: v[0] for k, v in parse_qs(url.query).items()}
            if url.path == "/_trafego":
                return self.responde(200, nuvem.trafego(q["gateway"], q["esquema"], q["host"], q["caminho"]))
            if self.command == "GET" and (todos := re.fullmatch(r"(/subscriptions/[^/]+)/providers/Microsoft\.Network/applicationGateways", url.path)):
                ids = [r["id"] for r in list(nuvem.recursos.values()) if r["id"].lower().startswith(todos[1].lower() + "/")]
                return self.responde(200, {"value": [r for r in map(nuvem.ler, ids) if r]})
            m = re.fullmatch(r"(/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\.Network/applicationGateways/[^/]+)(/\w+)?", url.path)
            if not m:
                return self.responde(404, {"error": {"code": "NotFound"}})
            rid, acao = m.groups()
            existe = rid.lower() in nuvem.recursos
            if self.command == "GET":
                r = nuvem.ler(rid)
                return self.responde(200, r) if r else self.responde(404, {"error": {"code": "ResourceNotFound"}})
            if self.command == "PUT":
                return self.responde(200 if existe else 201, {k: v for k, v in nuvem.gravar(rid, corpo).items() if k[0] != "_"})
            if not existe:
                return self.responde(204 if self.command == "DELETE" else 404)
            r = nuvem.recursos[rid.lower()]
            if self.command == "POST" and acao == "/backendhealth":
                return self.responde(200, nuvem.saude(rid))
            nuvem.gravacoes += 1
            fim = "Failed" if nuvem.falhar_conferencia else "Succeeded"
            nuvem.falhar_conferencia = False
            if self.command == "PATCH":
                r["tags"], r["etag"] = corpo["tags"], f'W/"{uuid.uuid4()}"'
                r["properties"]["provisioningState"] = fim
                return self.responde(200, nuvem.ler(rid))
            if self.command == "DELETE":
                nuvem.andar(rid, "Succeeded", "Deleting")
                r["_apagar"] = True
                if fim == "Failed":   # removeu, mas a resposta diz que não
                    nuvem.pendentes.pop(rid.lower())
                    del nuvem.recursos[rid.lower()]
                    return self.responde(500, {"error": {"code": "InternalServerError"}})
                return self.responde(202)
            r["properties"]["operationalState"] = {"/start": "Running", "/stop": "Stopped"}[acao]
            nuvem.andar(rid, fim, "Updating")
            return self.responde(202)

        def do_GET(self):
            try:
                self.trata()
            except Recusa as exc:
                self.responde(400, {"error": {"code": str(exc).split(":")[0], "message": str(exc)}})

        do_PUT = do_POST = do_PATCH = do_DELETE = do_GET

    s = ThreadingHTTPServer((anfitriao, porta), Pedido)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s, f"http://127.0.0.1:{s.server_address[1]}"
