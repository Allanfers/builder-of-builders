"""Transformações do Application Gateway: calcular o estado desejado, comparar e desfazer.

Tudo aqui é função pura sobre o JSON do gateway: não acessa rede nem disco.
A plataforma recebe sempre o gateway inteiro (o PUT substitui o recurso), então cada capacidade
parte do que foi lido, muda só o pedido e o restante segue igual.

Cada `ck(n, ...)` corresponde ao item n de `pre_checagens` no contract.yaml da capacidade.
"""
from __future__ import annotations

import base64
import copy
import datetime
import ipaddress
import re

from ansible.errors import AnsibleFilterError

# sub-recurso no technology.yaml -> lista na API
COLECOES = {
    "listener": "httpListeners",
    "regra": "requestRoutingRules",
    "backend_pool": "backendAddressPools",
    "configuracao_http": "backendHttpSettingsCollection",
    "probe": "probes",
    "certificado": "sslCertificates",
    "mapa_de_caminhos": "urlPathMaps",
    "redirecionamento": "redirectConfigurations",
    "conjunto_de_reescrita": "rewriteRuleSets",
    "porta_de_entrada": "frontendPorts",
    "ip_de_entrada": "frontendIPConfigurations",
    "ip_do_gateway": "gatewayIPConfigurations",
}
# Preenchidos pela plataforma: não entram em comparação nem voltam no PUT.
CALCULADOS = {"etag", "provisioningState", "resourceGuid", "operationalState", "type",
              "backendIPConfigurations", "publicCertData", "defaultPredefinedSslPolicy",
              "privateEndpointConnections"}
# O redirecionamento lista quem o usa; quem manda é a referência na regra.
REFERENCIAS_INVERSAS = {"requestRoutingRules", "urlPathMaps", "pathRules"}
# Valores que o contrato não pede e a API precisa.
PROTOCOLO_DO_DESTINO = "Http"   # INFERIDO INF-ANS-10
TEMPO_LIMITE_PADRAO = 30   # INFERIDO INF-ANS-11
CODIGOS_DE_ERRO = (400, 403, 404, 405, 408, 500, 502, 503, 504)
MAX_ESCALA = 125
HOST = re.compile(r"^(?=.{1,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$", re.I)
RESOURCE_ID = re.compile(r"^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\.Network/(.+)$", re.I)


class Atendido(Exception):
    """O estado atual já é o pedido."""


def _slug(texto):
    return re.sub(r"[^a-z0-9]+", "-", str(texto).lower()).strip("-")


def _nome_ref(ref):
    return ref["id"].rsplit("/", 1)[-1] if ref else None


def _endereco(valor):
    chave = "ipAddress" if _eh_ip(valor) else "fqdn"
    return {chave: valor}


def _eh_ip(valor):
    try:
        ipaddress.IPv4Address(valor)
        return True
    except ValueError:
        return False


def _endereco_valido(valor):
    # 10.0.0.999 tem forma de nome, mas é um IP errado
    if re.fullmatch(r"[0-9.]+", str(valor)):
        return _eh_ip(valor)
    return bool(HOST.match(str(valor)))


def _valor_endereco(item):
    return item.get("ipAddress") or item.get("fqdn")


def _tags(itens):
    pares = [str(i).split("=", 1) for i in itens or []]
    ok = all(len(p) == 2 and p[0].strip() and p[1].strip() for p in pares)
    ok = ok and len({p[0] for p in pares}) == len(pares)
    return ok, {p[0]: p[1] for p in pares if len(p) == 2}


def _entre(valor, menor, maior):
    return valor is None or menor <= int(valor) <= maior


class Gateway:
    """Cópia de trabalho do gateway, com as pré-checagens feitas até aqui."""

    def __init__(self, corpo, entradas, contexto):
        self.corpo = copy.deepcopy(corpo) or {}
        self.e = entradas
        self.ctx = contexto or {}
        self.checagens = []
        self.avisos = []

    @property
    def p(self):
        return self.corpo.setdefault("properties", {})

    def ck(self, item, ok, mensagem):
        self.checagens.append({"item": item, "ok": bool(ok), "mensagem": mensagem})
        return bool(ok)

    def parar_se_falhou(self):
        if any(not c["ok"] for c in self.checagens):
            raise Recusado()

    def lista(self, sub):
        return self.p.setdefault(COLECOES[sub], [])

    def acha(self, sub, nome):
        return next((i for i in self.lista(sub) if nome and i["name"].lower() == nome.lower()), None)

    def ref(self, sub, nome):
        return {"id": f"{self.corpo['id']}/{COLECOES[sub]}/{nome}"}

    def cria(self, sub, nome, props):
        if self.acha(sub, nome):
            self.checagens.append({"item": 0, "ok": False,
                                   "mensagem": f"Já existe {sub} com o nome {nome} e conteúdo diferente. Remova ou renomeie antes."})
            raise Recusado()
        self.lista(sub).append({"id": self.ref(sub, nome)["id"], "name": nome, "properties": props})
        return self.ref(sub, nome)

    def remove(self, sub, nome):
        self.p[COLECOES[sub]] = [i for i in self.lista(sub) if i["name"].lower() != nome.lower()]

    def usos(self, sub, nome):
        """Quantas referências existem a um item, em qualquer lugar do gateway."""
        fim = f"/{COLECOES[sub]}/{nome}".lower()

        def conta(no, chave=None):
            if isinstance(no, dict):
                proprio = isinstance(no.get("id"), str) and len(no) == 1 and no["id"].lower().endswith(fim)
                return int(proprio) + sum(conta(v, k) for k, v in no.items() if k != "id")
            if isinstance(no, list):
                return sum(conta(v) for v in no)
            return 0

        total = 0
        for colecao, itens in self.p.items():
            if isinstance(itens, list):
                for i in itens:
                    props = {k: v for k, v in i.get("properties", {}).items()
                             if not (colecao == "redirectConfigurations" and k in REFERENCIAS_INVERSAS)}
                    total += conta(props)
        return total

    def remove_se_livre(self, sub, ref):
        nome = _nome_ref(ref)
        if not nome or not self.acha(sub, nome):
            return
        if self.usos(sub, nome):
            self.avisos.append(f"{sub} {nome} ficou: é usado por mais alguém")
        else:
            self.remove(sub, nome)

    # Consultas -------------------------------------------------------------
    def hosts(self, listener):
        props = listener["properties"]
        return [h.lower() for h in props.get("hostNames") or ([props["hostName"]] if props.get("hostName") else [])]

    def listener_do_host(self, host, protocolo=None):
        achados = [i for i in self.lista("listener") if host.lower() in self.hosts(i)
                   and protocolo in (None, i["properties"]["protocol"])]
        # Com HTTP redirecionando para HTTPS há dois; o que publica é o HTTPS
        return next((i for i in achados if i["properties"]["protocol"] == "Https"), achados[0] if achados else None)

    def regra_do(self, listener):
        if not listener:
            return None
        return next((r for r in self.lista("regra")
                     if (_nome_ref(r["properties"].get("httpListener")) or "").lower() == listener["name"].lower()), None)

    def porta(self, numero):
        return next((i for i in self.lista("porta_de_entrada") if i["properties"]["port"] == numero), None)

    def ip_entrada(self):
        ips = self.lista("ip_de_entrada")
        return next((i for i in ips if i["properties"].get("publicIPAddress")), ips[0] if ips else None)

    def prioridade_livre(self):
        """Maior múltiplo livre antes das regras genéricas.

        Quem tem prioridade menor é avaliado antes. Host exato precisa vir antes de curinga e de
        listener sem host, senão nunca recebe tráfego.
        """
        usadas, genericas = set(), []
        for r in self.lista("regra"):
            usadas.add(r["properties"].get("priority"))
            dono = self.acha("listener", _nome_ref(r["properties"].get("httpListener")))
            nomes = self.hosts(dono) if dono else []
            if not nomes or any("*" in n or "?" in n for n in nomes):
                genericas.append(r["properties"].get("priority") or 20001)
        teto = min(genericas, default=20001)
        for candidato in list(range(100, teto, 10)) + list(range(1, teto)):
            if candidato not in usadas:
                return candidato
        raise AnsibleFilterError("Não há prioridade livre antes das regras genéricas deste gateway.")

    # Pré-checagens comuns ----------------------------------------------------
    def livre(self, item=1):
        ok = bool(self.corpo.get("id")) and self.p.get("provisioningState") == "Succeeded"
        self.ck(item, ok, "O gateway não existe ou tem outra mudança em andamento. Espere terminar e peça de novo.")
        self.parar_se_falhou()


class Recusado(Exception):
    """Uma pré-checagem falhou."""


# Certificado ----------------------------------------------------------------
def certificado_cobre(publico, hosts, agora=None):
    """Confere se o certificado público (PKCS#7 ou X.509 em base64) cobre os hosts e está na validade."""
    from cryptography import x509
    from cryptography.hazmat.primitives.serialization import pkcs7

    if not publico:
        return False, "o gateway não informou os dados públicos do certificado"
    bruto = base64.b64decode(publico)
    try:
        certs = pkcs7.load_der_pkcs7_certificates(bruto)
    except ValueError:
        certs = [x509.load_der_x509_certificate(bruto)]
    folha = next((c for c in certs if not _eh_autoridade(c)), certs[0])
    agora = agora or datetime.datetime.now(datetime.timezone.utc)
    if not folha.not_valid_before_utc <= agora <= folha.not_valid_after_utc:
        return False, f"o certificado vale de {folha.not_valid_before_utc:%d/%m/%Y} a {folha.not_valid_after_utc:%d/%m/%Y}"
    try:
        nomes = folha.extensions.get_extension_for_class(x509.SubjectAlternativeName).value.get_values_for_type(x509.DNSName)
    except x509.ExtensionNotFound:
        nomes = []
    for host in hosts:
        curinga = "*." + host.split(".", 1)[-1]
        if host.lower() not in [n.lower() for n in nomes] and curinga.lower() not in [n.lower() for n in nomes]:
            return False, f"o certificado não cobre {host}; ele cobre {', '.join(nomes) or 'nenhum nome'}"
    return True, "ok"


def _eh_autoridade(cert):
    from cryptography import x509
    try:
        return cert.extensions.get_extension_for_class(x509.BasicConstraints).value.ca
    except x509.ExtensionNotFound:
        return False


def _cobre(g, nome, hosts):
    cert = g.acha("certificado", nome)
    if not cert:
        return False, f"o certificado {nome} não está instalado"
    return certificado_cobre(cert["properties"].get("publicCertData"), hosts)


# Capacidades ------------------------------------------------------------------
def adicionar_url(g):
    e, host = g.e, g.e["host"].lower()
    s = _slug(host)
    g.livre(1)
    lst = g.listener_do_host(host, "Https")
    if lst:
        regra = g.regra_do(lst)
        pool = g.acha("backend_pool", _nome_ref((regra or {}).get("properties", {}).get("backendAddressPool")))
        cfg = g.acha("configuracao_http", _nome_ref((regra or {}).get("properties", {}).get("backendHttpSettings")))
        igual = (pool and cfg and [_valor_endereco(a) for a in pool["properties"].get("backendAddresses", [])] == [e["ip_backend"]]
                 and cfg["properties"]["port"] == int(e["porta_backend"])
                 and (_nome_ref(lst["properties"].get("sslCertificate")) or "").lower() == e["certificado"].lower())
        if igual:
            raise Atendido(f"{host} já está publicado com este destino")
    g.ck(2, not lst, f"{host} já está publicado neste gateway com outro destino. Use alterar-destino-da-url.")
    ok, motivo = _cobre(g, e["certificado"], [host])
    g.ck(3, ok, f"Certificado recusado: {motivo}. Instale ou escolha outro.")
    no_banco = g.ctx.get("ip_no_banco")
    g.ck(4, not no_banco or no_banco == e["ip_backend"] or g.ctx.get("divergencia_confirmada"),
         f"O banco tem {no_banco} para este destino e o pedido traz {e['ip_backend']}. Confirme qual vale.")
    porta, ip = g.porta(443), g.ip_entrada()
    if not porta or not ip:
        g.ck(0, False, "O gateway não tem porta 443 ou IP de entrada.")
    g.parar_se_falhou()
    pool = g.cria("backend_pool", f"pool-{s}", {"backendAddresses": [_endereco(e["ip_backend"])]})
    cfg = g.cria("configuracao_http", f"cfg-{s}", _config_http(e["porta_backend"]))
    lst = g.cria("listener", f"lst-{s}", {
        "frontendIPConfiguration": {"id": ip["id"]}, "frontendPort": {"id": porta["id"]}, "protocol": "Https",
        "hostNames": [host], "requireServerNameIndication": True, "sslCertificate": g.ref("certificado", e["certificado"])})
    g.cria("regra", f"rgr-{s}", {"ruleType": "Basic", "priority": g.prioridade_livre(), "httpListener": lst,
                                 "backendAddressPool": pool, "backendHttpSettings": cfg})


def _config_http(porta):
    return {"port": int(porta), "protocol": PROTOCOLO_DO_DESTINO, "cookieBasedAffinity": "Disabled",
            "requestTimeout": TEMPO_LIMITE_PADRAO}


def remover_url(g):
    host = g.e["host"].lower()
    g.livre(1)
    lst = g.listener_do_host(host)
    if not lst:
        raise Atendido(f"{host} não está publicado neste gateway")
    g.ck(2, len(g.hosts(lst)) == 1, f"O listener atende {', '.join(g.hosts(lst))}. Separe os nomes antes de remover um deles.")
    alvo = f"/{COLECOES['listener']}/{lst['name']}".lower()
    apontam = [r["name"] for r in g.lista("redirecionamento")
               if ((r["properties"].get("targetListener") or {}).get("id", "")).lower().endswith(alvo)]
    g.ck(3, not apontam, f"O redirecionamento {', '.join(apontam)} leva para este host. Remova-o antes.")
    g.ck(4, len(g.lista("listener")) > 1 and len(g.lista("regra")) > 1,
         "Este é o último listener do gateway. Use remover-gateway se ele não é mais necessário.")
    g.parar_se_falhou()
    regra = g.regra_do(lst)
    g.remove("listener", lst["name"])
    if regra:
        _remove_regra(g, regra)


def _remove_regra(g, regra):
    props = regra["properties"]
    g.remove("regra", regra["name"])
    mapa = g.acha("mapa_de_caminhos", _nome_ref(props.get("urlPathMap")))
    destinos = [(props.get("backendAddressPool"), props.get("backendHttpSettings"))]
    if mapa and not g.usos("mapa_de_caminhos", mapa["name"]):
        mp = mapa["properties"]
        destinos.append((mp.get("defaultBackendAddressPool"), mp.get("defaultBackendHttpSettings")))
        destinos += [(r["properties"].get("backendAddressPool"), r["properties"].get("backendHttpSettings"))
                     for r in mp.get("pathRules", [])]
        g.remove("mapa_de_caminhos", mapa["name"])
    g.remove_se_livre("redirecionamento", props.get("redirectConfiguration"))
    g.remove_se_livre("conjunto_de_reescrita", props.get("rewriteRuleSet"))
    for pool, cfg in destinos:
        g.remove_se_livre("backend_pool", pool)
        g.remove_se_livre("configuracao_http", cfg)


def alterar_destino_da_url(g):
    e, host = g.e, g.e["host"].lower()
    g.livre(1)
    regra = g.regra_do(g.listener_do_host(host))
    basica = bool(regra) and regra["properties"]["ruleType"] == "Basic" and bool(regra["properties"].get("backendAddressPool"))
    g.ck(2, basica, f"{host} não está publicado em uma regra básica neste gateway.")
    novos = [str(x).strip() for x in e["enderecos_backend"]]
    g.ck(3, novos and len(set(novos)) == len(novos) and all(map(_endereco_valido, novos)),
         f"Há endereço inválido ou repetido em {novos}.")
    g.parar_se_falhou()
    pool = g.acha("backend_pool", _nome_ref(regra["properties"]["backendAddressPool"]))
    if sorted(_valor_endereco(a) for a in pool["properties"].get("backendAddresses", [])) == sorted(novos):
        raise Atendido(f"{host} já usa estes servidores")
    lista = [_endereco(n) for n in novos]
    if g.usos("backend_pool", pool["name"]) > 1:
        nome = f"pool-{_slug(host)}"
        nome = nome if not g.acha("backend_pool", nome) else f"{nome}-2"
        regra["properties"]["backendAddressPool"] = g.cria("backend_pool", nome, {"backendAddresses": lista})
        g.avisos.append(f"O pool {pool['name']} é compartilhado e ficou como estava; a URL passou para {nome}")
    else:
        pool["properties"]["backendAddresses"] = lista


def adicionar_rota_por_caminho(g):
    e, host = g.e, g.e["host"].lower()
    g.livre(1)
    regra = g.regra_do(g.listener_do_host(host))
    ok = bool(regra) and not regra["properties"].get("redirectConfiguration")
    g.ck(2, ok, f"{host} não está publicado neste gateway, ou a regra dele é um redirecionamento.")
    g.parar_se_falhou()
    novos = [str(x).strip() for x in e["enderecos_backend"]]
    mapa = g.acha("mapa_de_caminhos", _nome_ref(regra["properties"].get("urlPathMap")))
    rota = _rota(mapa, e["caminho"])
    if rota:
        pool = g.acha("backend_pool", _nome_ref(rota["properties"].get("backendAddressPool")))
        cfg = g.acha("configuracao_http", _nome_ref(rota["properties"].get("backendHttpSettings")))
        if (pool and cfg and sorted(_valor_endereco(a) for a in pool["properties"].get("backendAddresses", [])) == sorted(novos)
                and cfg["properties"]["port"] == int(e["porta_backend"])):
            raise Atendido(f"{e['caminho']} já vai para este destino")
    g.ck(3, not rota, f"{e['caminho']} já tem rota em {host}, com outro destino.")
    g.ck(4, novos and len(set(novos)) == len(novos) and all(map(_endereco_valido, novos)),
         f"Há endereço inválido ou repetido em {novos}.")
    g.ck(5, _entre(e["porta_backend"], 1, 65535), "A porta deve estar entre 1 e 65535.")
    g.parar_se_falhou()
    s = f"{_slug(host)}-{_slug(e['caminho']) or 'raiz'}"
    pool = g.cria("backend_pool", f"pool-{s}", {"backendAddresses": [_endereco(n) for n in novos]})
    cfg = g.cria("configuracao_http", f"cfg-{s}", _config_http(e["porta_backend"]))
    nome_mapa = mapa["name"] if mapa else f"map-{_slug(host)}"
    nova = {"id": f"{g.ref('mapa_de_caminhos', nome_mapa)['id']}/pathRules/{_slug(e['caminho']) or 'raiz'}",
            "name": _slug(e["caminho"]) or "raiz",
            "properties": {"paths": [e["caminho"]], "backendAddressPool": pool, "backendHttpSettings": cfg}}
    if mapa:
        mapa["properties"]["pathRules"].append(nova)
        return
    props = regra["properties"]
    corpo = {"defaultBackendAddressPool": props.pop("backendAddressPool"),
             "defaultBackendHttpSettings": props.pop("backendHttpSettings"), "pathRules": [nova]}
    if props.get("rewriteRuleSet"):
        corpo["defaultRewriteRuleSet"] = props.pop("rewriteRuleSet")
    props["urlPathMap"] = g.cria("mapa_de_caminhos", nome_mapa, corpo)
    props["ruleType"] = "PathBasedRouting"


def _rota(mapa, caminho):
    return next((r for r in (mapa or {}).get("properties", {}).get("pathRules", [])
                 if caminho.lower() in [c.lower() for c in r["properties"]["paths"]]), None)


def remover_rota_por_caminho(g):
    e, host = g.e, g.e["host"].lower()
    g.livre(1)
    regra = g.regra_do(g.listener_do_host(host))
    g.ck(2, regra, f"{host} não está publicado neste gateway.")
    g.parar_se_falhou()
    mapa = g.acha("mapa_de_caminhos", _nome_ref(regra["properties"].get("urlPathMap")))
    rota = _rota(mapa, e["caminho"])
    if not rota:
        raise Atendido(f"{e['caminho']} não tem rota em {host}")
    mp = mapa["properties"]
    if len(rota["properties"]["paths"]) > 1:
        rota["properties"]["paths"] = [c for c in rota["properties"]["paths"] if c.lower() != e["caminho"].lower()]
        return
    mp["pathRules"] = [r for r in mp["pathRules"] if r["name"] != rota["name"]]
    if not mp["pathRules"] and g.usos("mapa_de_caminhos", mapa["name"]) == 1:
        props = regra["properties"]
        props.pop("urlPathMap")
        props["ruleType"] = "Basic"
        for de, para in (("defaultBackendAddressPool", "backendAddressPool"), ("defaultBackendHttpSettings", "backendHttpSettings"),
                         ("defaultRewriteRuleSet", "rewriteRuleSet"), ("defaultRedirectConfiguration", "redirectConfiguration")):
            if mp.get(de):
                props[para] = mp[de]
        g.remove("mapa_de_caminhos", mapa["name"])
    g.remove_se_livre("backend_pool", rota["properties"].get("backendAddressPool"))
    g.remove_se_livre("configuracao_http", rota["properties"].get("backendHttpSettings"))


def redirecionar_url(g):
    e, host = g.e, g.e["host"].lower()
    s = _slug(host)
    g.livre(1)
    tipo, destino = e.get("tipo_de_redirecionamento") or "Permanent", e.get("url_de_destino")
    http, https = g.listener_do_host(host, "Http"), g.listener_do_host(host, "Https")
    props = {"redirectType": tipo, "includePath": True, "includeQueryString": True}
    if destino:
        props["targetUrl"] = destino
        props["includePath"] = False
    elif https:
        props["targetListener"] = {"id": https["id"]}
    if http:
        regra = g.regra_do(http)
        atual = g.acha("redirecionamento", _nome_ref((regra or {}).get("properties", {}).get("redirectConfiguration")))
        if atual and {k: v for k, v in atual["properties"].items() if k not in REFERENCIAS_INVERSAS | CALCULADOS} == props:
            raise Atendido(f"{host} já redireciona para este destino")
    porta = g.porta(80)
    g.ck(2, porta, "O gateway não tem porta de entrada 80.")
    g.ck(3, not http, f"{host} já tem um listener HTTP na porta 80.")
    g.ck(4, destino or https, f"{host} não está publicado em HTTPS. Publique antes ou informe url_de_destino.")
    g.parar_se_falhou()
    lst = g.cria("listener", f"lst-{s}-http", {
        "frontendIPConfiguration": {"id": g.ip_entrada()["id"]}, "frontendPort": {"id": porta["id"]},
        "protocol": "Http", "hostNames": [host], "requireServerNameIndication": False})
    red = g.cria("redirecionamento", f"red-{s}", props)
    g.cria("regra", f"rgr-{s}-http", {"ruleType": "Basic", "priority": g.prioridade_livre(), "httpListener": lst,
                                      "redirectConfiguration": red})


def reescrever_requisicao(g):
    e, host = g.e, g.e["host"].lower()
    g.livre(1)
    regra = g.regra_do(g.listener_do_host(host))
    g.ck(2, regra and regra["properties"]["ruleType"] == "Basic" and not regra["properties"].get("redirectConfiguration"),
         f"{host} não está publicado em uma regra básica.")
    g.parar_se_falhou()
    conjunto = g.acha("conjunto_de_reescrita", _nome_ref(regra["properties"].get("rewriteRuleSet")))
    g.ck(3, not conjunto or g.usos("conjunto_de_reescrita", conjunto["name"]) == 1,
         "O conjunto de reescrita é usado por outra URL. Separe os conjuntos antes.")
    g.parar_se_falhou()
    cab = {"headerName": e["cabecalho"], "headerValue": e["valor"]}
    if not conjunto:
        regra["properties"]["rewriteRuleSet"] = g.cria("conjunto_de_reescrita", f"rws-{_slug(host)}",
                                                       {"rewriteRules": [_reescrita(cab, 100)]})
        return
    regras = conjunto["properties"].setdefault("rewriteRules", [])
    for r in regras:
        for atual in r.get("actionSet", {}).get("requestHeaderConfigurations", []):
            if atual["headerName"].lower() == cab["headerName"].lower() and not r.get("conditions"):
                if atual["headerValue"] == cab["headerValue"]:
                    raise Atendido(f"{host} já envia {cab['headerName']} com este valor")
                atual["headerValue"] = cab["headerValue"]
                return
    regras.append(_reescrita(cab, max((r.get("ruleSequence", 0) for r in regras), default=0) + 10))


def _reescrita(cab, sequencia):
    return {"name": f"cab-{_slug(cab['headerName'])}", "ruleSequence": sequencia, "conditions": [],
            "actionSet": {"requestHeaderConfigurations": [cab], "responseHeaderConfigurations": []}}


def definir_pagina_de_erro(g):
    e, host = g.e, g.e["host"].lower()
    g.livre(1)
    lst = g.listener_do_host(host)
    g.ck(2, lst, f"{host} não está publicado neste gateway.")
    g.ck(3, int(e["codigo_http"]) in CODIGOS_DE_ERRO, f"Código {e['codigo_http']} não é aceito. Use um de {CODIGOS_DE_ERRO}.")
    g.parar_se_falhou()
    codigo = f"HttpStatus{int(e['codigo_http'])}"
    paginas = lst["properties"].setdefault("customErrorConfigurations", [])
    atual = next((x for x in paginas if x["statusCode"] == codigo), None)
    if atual and atual["customErrorPageUrl"] == e["url_da_pagina"]:
        raise Atendido("A página já está definida")
    if atual:
        atual["customErrorPageUrl"] = e["url_da_pagina"]
    else:
        paginas.append({"statusCode": codigo, "customErrorPageUrl": e["url_da_pagina"]})


def _pool(g, item):
    pool = g.acha("backend_pool", g.e["backend_pool"])
    g.ck(item, pool, f"O backend pool {g.e['backend_pool']} não existe neste gateway.")
    g.parar_se_falhou()
    return pool, pool["properties"].setdefault("backendAddresses", [])


def adicionar_servidor(g):
    g.livre(1)
    _, enderecos = _pool(g, 2)
    novo = g.e["endereco"]
    g.ck(3, _endereco_valido(novo), f"{novo} não é um IPv4 nem um nome válido.")
    g.parar_se_falhou()
    if novo.lower() in [_valor_endereco(a).lower() for a in enderecos]:
        raise Atendido(f"{novo} já está no grupo")
    enderecos.append(_endereco(novo))


def retirar_servidor(g):
    g.livre(1)
    pool, enderecos = _pool(g, 2)
    alvo = g.e["endereco"].lower()
    if alvo not in [_valor_endereco(a).lower() for a in enderecos]:
        raise Atendido(f"{alvo} não está no grupo")
    g.ck(3, len(enderecos) > 1, "Este é o último servidor do grupo; sem ele a URL sai do ar.")
    sem = [n for n in _configs_do_pool(g, pool["name"])
           if not (g.acha("configuracao_http", n)["properties"].get("connectionDraining") or {}).get("enabled")]
    g.ck(4, not sem, f"Sem drenagem de conexões em {', '.join(sem)}. Ligue antes com ajustar-comunicacao-com-destino.")
    g.parar_se_falhou()
    pool["properties"]["backendAddresses"] = [a for a in enderecos if _valor_endereco(a).lower() != alvo]


def _configs_do_pool(g, nome):
    pares = [(r["properties"].get("backendAddressPool"), r["properties"].get("backendHttpSettings")) for r in g.lista("regra")]
    for m in g.lista("mapa_de_caminhos"):
        mp = m["properties"]
        pares.append((mp.get("defaultBackendAddressPool"), mp.get("defaultBackendHttpSettings")))
        pares += [(r["properties"].get("backendAddressPool"), r["properties"].get("backendHttpSettings")) for r in mp["pathRules"]]
    return sorted({_nome_ref(c) for p, c in pares if c and (_nome_ref(p) or "").lower() == nome.lower()})


def ajustar_comunicacao_com_destino(g):
    e = g.e
    g.livre(1)
    cfg = g.acha("configuracao_http", e["configuracao_http"])
    g.ck(2, cfg, f"A configuração HTTP {e['configuracao_http']} não existe neste gateway.")
    porta, tempo, afinidade, dreno = (e.get(k) for k in ("porta", "tempo_limite", "afinidade", "drenagem_segundos"))
    g.ck(3, any(v is not None for v in (porta, tempo, afinidade, dreno)), "Informe ao menos um valor para mudar.")
    g.ck(4, _entre(porta, 1, 65535) and _entre(tempo, 1, 86400) and _entre(dreno, 0, 3600),
         "Limites: porta de 1 a 65535, tempo_limite de 1 a 86400, drenagem_segundos de 0 a 3600.")
    g.parar_se_falhou()
    p = cfg["properties"]
    antes = copy.deepcopy(p)
    if porta is not None:
        p["port"] = int(porta)
    if tempo is not None:
        p["requestTimeout"] = int(tempo)
    if afinidade is not None:
        p["cookieBasedAffinity"] = "Enabled" if afinidade else "Disabled"
    if dreno is not None:
        # drainTimeoutInSec aceita de 1 a 3600, então desligar não pode mandar zero
        p["connectionDraining"] = {"enabled": int(dreno) > 0, "drainTimeoutInSec": int(dreno) or 1}
        if int(dreno) == 0 and not (antes.get("connectionDraining") or {}).get("enabled"):
            p["connectionDraining"] = antes.get("connectionDraining")
            if p["connectionDraining"] is None:
                p.pop("connectionDraining")
    if p == antes:
        raise Atendido("A configuração já tem estes valores")


def consultar_saude_dos_destinos(g):
    g.ck(1, g.corpo.get("id") and g.p.get("operationalState") == "Running", "O gateway não existe ou está desligado.")
    nome = g.e.get("backend_pool")
    g.ck(2, not nome or g.acha("backend_pool", nome), f"O backend pool {nome} não existe neste gateway.")


def _valores_probe(e):
    return {api: (int(e[k]) if api != "path" else e[k]) for k, api in
            (("caminho", "path"), ("intervalo", "interval"), ("tempo_limite", "timeout"), ("limite_de_falhas", "unhealthyThreshold"))
            if e.get(k) is not None}


def _limites_probe(g, item):
    e = g.e
    g.ck(item, _entre(e.get("intervalo"), 1, 86400) and _entre(e.get("tempo_limite"), 1, 86400) and _entre(e.get("limite_de_falhas"), 1, 20),
         "Limites: intervalo e tempo_limite de 1 a 86400, limite_de_falhas de 1 a 20.")


def criar_probe(g):
    e = g.e
    g.livre(1)
    cfg = g.acha("configuracao_http", e["configuracao_http"])
    # Valores usados quando a pessoa não informa
    padrao = {"interval": 30, "timeout": 30, "unhealthyThreshold": 3}   # INFERIDO INF-ANS-12
    props = {"protocol": "Http", "host": e["host_da_checagem"], **padrao, **_valores_probe(e)}
    if cfg:
        props["protocol"] = cfg["properties"]["protocol"]
    atual = g.acha("probe", _nome_ref((cfg or {}).get("properties", {}).get("probe")))
    if atual and all(atual["properties"].get(k) == v for k, v in props.items()):
        raise Atendido("A configuração já usa uma checagem igual")
    g.ck(2, cfg and not atual, f"A configuração {e['configuracao_http']} não existe ou já usa outra checagem própria. Use ajustar-probe.")
    _limites_probe(g, 3)
    g.parar_se_falhou()
    cfg["properties"]["probe"] = g.cria("probe", f"prb-{re.sub('^cfg-', '', cfg['name'])}", props)


def ajustar_probe(g):
    g.livre(1)
    prb = g.acha("probe", g.e["probe"])
    g.ck(2, prb, f"O probe {g.e['probe']} não existe neste gateway.")
    novos = _valores_probe(g.e)
    g.ck(3, novos, "Informe ao menos um valor para mudar.")
    _limites_probe(g, 4)
    g.parar_se_falhou()
    if all(prb["properties"].get(k) == v for k, v in novos.items()):
        raise Atendido("O probe já tem estes valores")
    prb["properties"].update(novos)


def remover_probe(g):
    g.livre(1)
    prb = g.acha("probe", g.e["probe"])
    if not prb:
        raise Atendido("O probe não existe neste gateway")
    for cfg in g.lista("configuracao_http"):
        if (_nome_ref(cfg["properties"].get("probe")) or "").lower() == prb["name"].lower():
            cfg["properties"].pop("probe")
            g.avisos.append(f"{cfg['name']} volta à checagem padrão")
    g.remove("probe", prb["name"])


def instalar_certificado(g):
    e = g.e
    g.livre(1)
    ref = e["referencia_cofre"].rstrip("/")
    atual = g.acha("certificado", e["certificado"])
    mesmo = atual and (atual["properties"].get("keyVaultSecretId") or "").rstrip("/") == ref
    if mesmo:
        raise Atendido("O certificado já está instalado com esta referência")
    g.ck(2, not atual, f"Já existe um certificado {e['certificado']} com outra referência. Escolha outro nome.")
    g.ck(3, (g.corpo.get("identity") or {}).get("userAssignedIdentities"),
         "O gateway não tem identidade gerenciada para ler o cofre.")
    g.parar_se_falhou()
    g.cria("certificado", e["certificado"], {"keyVaultSecretId": ref})


def trocar_certificado_da_url(g):
    e, host = g.e, g.e["host"].lower()
    g.livre(1)
    lst = g.listener_do_host(host, "Https")
    g.ck(2, lst, f"{host} não está publicado em HTTPS neste gateway.")
    g.ck(3, g.acha("certificado", e["certificado"]), f"O certificado {e['certificado']} não está instalado. Use instalar-certificado.")
    g.parar_se_falhou()
    ok, motivo = _cobre(g, e["certificado"], g.hosts(lst))
    g.ck(4, ok, f"Certificado recusado: {motivo}.")
    g.parar_se_falhou()
    if (_nome_ref(lst["properties"].get("sslCertificate")) or "").lower() == e["certificado"].lower():
        raise Atendido("A URL já usa este certificado")
    lst["properties"]["sslCertificate"] = g.ref("certificado", g.acha("certificado", e["certificado"])["name"])


def remover_certificado(g):
    g.livre(1)
    cert = g.acha("certificado", g.e["certificado"])
    if not cert:
        raise Atendido("O certificado não está neste gateway")
    g.ck(2, not g.usos("certificado", cert["name"]), "O certificado está em uso por um listener. Troque-o antes.")
    g.ck(3, cert["properties"].get("keyVaultSecretId"), "O certificado foi enviado como arquivo e não poderia ser recriado.")
    g.parar_se_falhou()
    g.remove("certificado", cert["name"])


def ajustar_politica_tls(g):
    g.livre(1)
    nova = {"policyType": "Predefined", "policyName": g.e["politica"]}
    if g.p.get("sslPolicy") == nova:
        raise Atendido("A política já está em vigor")
    g.p["sslPolicy"] = nova


def associar_politica_de_waf(g):
    e, host = g.e, (g.e.get("host") or "").lower()
    g.livre(1)
    g.ck(2, g.p["sku"]["tier"] == "WAF_v2", f"O gateway é {g.p['sku']['tier']}; WAF exige WAF_v2.")
    lst = g.listener_do_host(host) if host else None
    g.ck(3, not host or lst, f"{host} não está publicado neste gateway.")
    g.parar_se_falhou()
    alvo = lst["properties"] if lst else g.p
    if ((alvo.get("firewallPolicy") or {}).get("id") or "").lower() == e["politica_waf"].lower():
        raise Atendido("A política já está associada")
    alvo["firewallPolicy"] = {"id": e["politica_waf"]}


def _escala_ok(e):
    menor, maior = int(e["minimo"]), int(e["maximo"])
    return 0 <= menor <= MAX_ESCALA and 2 <= maior <= MAX_ESCALA and menor <= maior


def ajustar_escala(g):
    g.livre(1)
    g.ck(2, g.p["sku"]["tier"].endswith("_v2") and g.p.get("autoscaleConfiguration"), "O gateway não usa escala automática.")
    g.ck(3, _escala_ok(g.e), f"Escala inválida: mínimo de 0 a {MAX_ESCALA}, máximo de 2 a {MAX_ESCALA}, mínimo até o máximo.")
    g.parar_se_falhou()
    nova = {"minCapacity": int(g.e["minimo"]), "maxCapacity": int(g.e["maximo"])}
    if g.p["autoscaleConfiguration"] == nova:
        raise Atendido("A escala já é a pedida")
    g.p["autoscaleConfiguration"] = nova


def ligar_ou_desligar_http2(g):
    g.livre(1)
    g.parar_se_falhou()
    ligado = g.e["acao"] == "ligar"
    if bool(g.p.get("enableHttp2")) == ligado:
        raise Atendido(f"O HTTP/2 já está {'ligado' if ligado else 'desligado'}")
    g.p["enableHttp2"] = ligado


def atualizar_tags(g):
    g.livre(1)
    ok, novas = _tags(g.e["tags"])
    g.ck(2, ok and novas, "Cada tag deve estar no formato chave=valor, sem chave repetida.")
    juntas = {**(g.corpo.get("tags") or {}), **novas}
    faltam = [t for t in g.ctx.get("tags_obrigatorias", []) if not juntas.get(t)]
    g.ck(3, not faltam, f"Faltam as tags obrigatórias: {', '.join(faltam)}.")
    g.parar_se_falhou()
    if juntas == g.corpo.get("tags"):
        raise Atendido("As tags já têm estes valores")
    g.corpo["tags"] = juntas


def criar_gateway(g):
    e = g.e
    ok_tags, tags = _tags(e["tags"])
    ident = f"/subscriptions/{g.ctx['assinatura']}/resourceGroups/{e['grupo_de_recursos']}/providers/Microsoft.Network/applicationGateways/{e['nome']}"
    if g.corpo.get("id"):
        p = g.p
        igual = (p["sku"]["name"] == e["sku"] and g.corpo.get("location") == e["regiao"] and g.corpo.get("tags") == tags
                 and p.get("autoscaleConfiguration") == {"minCapacity": int(e["minimo"]), "maxCapacity": int(e["maximo"])})
        if igual and p.get("provisioningState") == "Succeeded":
            raise Atendido("O gateway já existe com esta configuração")
        g.ck(1, False, f"Já existe um gateway {e['nome']} com outra configuração.")
        g.parar_se_falhou()
    g.ck(1, True, "")
    g.ck(2, _escala_ok(e), f"Escala inválida: mínimo de 0 a {MAX_ESCALA}, máximo de 2 a {MAX_ESCALA}, mínimo até o máximo.")
    faltam = [t for t in g.ctx.get("tags_obrigatorias", []) if not tags.get(t)]
    g.ck(3, ok_tags and not faltam, f"Tags fora do formato ou faltando: {', '.join(faltam) or 'confira chave=valor'}.")
    tipo_subnet, tipo_ip = (RESOURCE_ID.match(e[k]) for k in ("subnet", "ip_publico"))
    g.ck(4, tipo_subnet and re.fullmatch(r"virtualNetworks/[^/]+/subnets/[^/]+", tipo_subnet[1], re.I)
         and tipo_ip and re.fullmatch(r"publicIPAddresses/[^/]+", tipo_ip[1], re.I), "O Resource ID da subnet ou do IP público é inválido.")
    g.parar_se_falhou()
    g.corpo = {"id": ident, "name": e["nome"], "location": e["regiao"], "tags": tags, "properties": {
        "sku": {"name": e["sku"], "tier": e["sku"]}, "enableHttp2": True,  # INFERIDO INF-ANS-13
        "autoscaleConfiguration": {"minCapacity": int(e["minimo"]), "maxCapacity": int(e["maximo"])},
        "sslPolicy": {"policyType": "Predefined", "policyName": "AppGwSslPolicy20220101"}}}  # INFERIDO INF-ANS-14
    g.cria("ip_do_gateway", "ip-gateway", {"subnet": {"id": e["subnet"]}})
    ip = g.cria("ip_de_entrada", "ip-publico", {"privateIPAllocationMethod": "Dynamic", "publicIPAddress": {"id": e["ip_publico"]}})
    http = g.cria("porta_de_entrada", "porta-80", {"port": 80})
    g.cria("porta_de_entrada", "porta-443", {"port": 443})
    pool = g.cria("backend_pool", "pool-inicial", {"backendAddresses": []})
    cfg = g.cria("configuracao_http", "cfg-inicial", _config_http(80))
    lst = g.cria("listener", "lst-inicial", {"frontendIPConfiguration": ip, "frontendPort": http, "protocol": "Http",
                                             "hostNames": [], "requireServerNameIndication": False})
    g.cria("regra", "rgr-inicial", {"ruleType": "Basic", "priority": 20000, "httpListener": lst,
                                    "backendAddressPool": pool, "backendHttpSettings": cfg})


def _confirmou(g, item):
    g.ck(item, g.e["confirmacao"].lower() == g.corpo["name"].lower(), "A confirmação não é igual ao nome do gateway.")


def remover_gateway(g):
    if not g.corpo.get("id"):
        raise Atendido("O gateway não existe")
    g.livre(1)
    _confirmou(g, 2)
    hosts = sorted({h for i in g.lista("listener") for h in g.hosts(i)})
    g.ck(3, not hosts, f"O gateway ainda publica {', '.join(hosts)}. Remova cada URL antes.")
    sem = [c["name"] for c in g.lista("certificado") if not c["properties"].get("keyVaultSecretId")]
    g.ck(4, not sem, f"Certificados enviados como arquivo não podem ser recriados: {', '.join(sem)}.")


def ligar_ou_desligar_gateway(g):
    g.livre(1)
    _confirmou(g, 2)
    g.parar_se_falhou()
    if g.p.get("operationalState") == {"ligar": "Running", "desligar": "Stopped"}[g.e["acao"]]:
        raise Atendido("O gateway já está neste estado")
    g.avisos += [f"Endereço afetado: {h}" for i in g.lista("listener") for h in g.hosts(i)]


CAPACIDADES = {f.__name__.replace("_", "-"): f for f in (
    adicionar_url, remover_url, alterar_destino_da_url, adicionar_rota_por_caminho, remover_rota_por_caminho, redirecionar_url,
    reescrever_requisicao, definir_pagina_de_erro, adicionar_servidor, retirar_servidor, ajustar_comunicacao_com_destino,
    consultar_saude_dos_destinos, criar_probe, ajustar_probe, remover_probe, instalar_certificado, trocar_certificado_da_url,
    remover_certificado, ajustar_politica_tls, associar_politica_de_waf, ajustar_escala, atualizar_tags, criar_gateway,
    ligar_ou_desligar_http2, remover_gateway, ligar_ou_desligar_gateway)}
OPERACOES = {"consultar-saude-dos-destinos": "saude", "atualizar-tags": "patch", "remover-gateway": "delete",
             "ligar-ou-desligar-gateway": "estado", "criar-gateway": "criar"}


# Filtros ------------------------------------------------------------------------
def limpar(no):
    """Tira o que a plataforma calcula, para comparar e para enviar."""
    if isinstance(no, dict):
        return {k: limpar(v) for k, v in no.items() if k not in CALCULADOS}
    if isinstance(no, list):
        return [limpar(v) for v in no]
    return no


def _comparavel(corpo):
    corpo = limpar(corpo or {})
    for r in corpo.get("properties", {}).get("redirectConfigurations", []):
        for k in REFERENCIAS_INVERSAS:
            r["properties"].pop(k, None)
    return corpo


def comparar(antes, depois):
    """Lista as mudanças, item a item. É o registro que o rollback usa."""
    a, d = _comparavel(antes), _comparavel(depois)
    mudancas = []

    def valores(onde, nome, x, y):
        for campo in sorted(set(x) | set(y)):
            if x.get(campo) != y.get(campo):
                mudancas.append({"onde": onde, "nome": nome, "campo": campo, "acao": "alterado",
                                 "antes": x.get(campo), "depois": y.get(campo)})

    valores("raiz", None, {k: v for k, v in a.items() if k not in ("properties", "tags")},
            {k: v for k, v in d.items() if k not in ("properties", "tags")})
    valores("tags", None, a.get("tags") or {}, d.get("tags") or {})
    pa, pd = a.get("properties", {}), d.get("properties", {})
    listas = set(COLECOES.values())
    valores("properties", None, {k: v for k, v in pa.items() if k not in listas}, {k: v for k, v in pd.items() if k not in listas})
    for colecao in COLECOES.values():
        ia, idep = ({i["name"].lower(): i for i in p.get(colecao, [])} for p in (pa, pd))
        for n in sorted(set(ia) | set(idep)):
            if n not in ia:
                mudancas.append({"onde": colecao, "nome": idep[n]["name"], "campo": None, "acao": "criado", "antes": None, "depois": idep[n]})
            elif n not in idep:
                mudancas.append({"onde": colecao, "nome": ia[n]["name"], "campo": None, "acao": "removido", "antes": ia[n], "depois": None})
            else:
                valores(colecao, ia[n]["name"], ia[n].get("properties", {}), idep[n].get("properties", {}))
    return mudancas


def desfazer(atual, mudancas):
    """Aplica o inverso das mudanças sobre o estado de agora, sem tocar no que mudou depois."""
    novo = limpar(copy.deepcopy(atual))
    props = novo.setdefault("properties", {})
    for m in mudancas:
        if m["onde"] in ("raiz", "tags", "properties"):
            alvo = {"raiz": novo, "properties": props}.get(m["onde"])
            if alvo is None:
                alvo = novo.setdefault("tags", {})
        else:
            itens = props.setdefault(m["onde"], [])
            achado = next((i for i in itens if i["name"].lower() == m["nome"].lower()), None)
            if m["acao"] == "criado":
                props[m["onde"]] = [i for i in itens if i is not achado]
                continue
            if m["acao"] == "removido":
                if not achado:
                    itens.append(copy.deepcopy(m["antes"]))
                continue
            if not achado:
                continue
            alvo = achado["properties"]
        # Ninguém mexeu depois: volta exata, inclusive na ordem, que vale para rotas por caminho.
        # Alguém mexeu: listas são desfeitas item a item, para preservar o que a outra pessoa incluiu.
        agora = alvo.get(m["campo"])
        if agora != m["depois"] and all(isinstance(v, list) for v in (m["antes"], m["depois"], agora)):
            saiu = [i for i in m["antes"] if i not in m["depois"]]
            entrou = [i for i in m["depois"] if i not in m["antes"]]
            alvo[m["campo"]] = [i for i in agora if i not in entrou] + [i for i in saiu if i not in agora]
        elif m["antes"] is None:
            alvo.pop(m["campo"], None)
        else:
            alvo[m["campo"]] = copy.deepcopy(m["antes"])
    return novo


def planejar(atual, capacidade, entradas, contexto=None):
    """Confere o pedido e calcula o estado desejado. Não altera nada."""
    if capacidade not in CAPACIDADES:
        raise AnsibleFilterError(f"Capacidade desconhecida: {capacidade}")
    limpas = {k: (None if v == "" else v) for k, v in entradas.items()}
    g = Gateway(atual, limpas, contexto)
    atendido, motivo = False, ""
    try:
        CAPACIDADES[capacidade](g)
    except Atendido as exc:
        atendido, motivo = all(c["ok"] for c in g.checagens), str(exc)
        g.corpo = copy.deepcopy(atual) or {}
    except Recusado:
        g.corpo = copy.deepcopy(atual) or {}
    operacao = OPERACOES.get(capacidade, "put")
    return {"operacao": "nenhuma" if atendido else operacao, "atendido": atendido, "motivo": motivo,
            "checagens": g.checagens, "avisos": g.avisos, "desejado": limpar(g.corpo),
            "mudancas": [] if atendido else comparar(atual, g.corpo)}


def _contem(esperado, lido):
    """O lido tem tudo o que era esperado? A plataforma pode devolver campos a mais, com valor padrão."""
    if isinstance(esperado, dict):
        return isinstance(lido, dict) and all(_contem(v, lido.get(k)) for k, v in esperado.items())
    if isinstance(esperado, list):
        return isinstance(lido, list) and len(esperado) == len(lido) and all(any(_contem(e, i) for i in lido) for e in esperado)
    if isinstance(esperado, str) and esperado.startswith("/subscriptions/"):
        return str(lido).lower() == esperado.lower()
    return esperado == lido


def conferir(lido, antes, mudancas):
    """Compara o que foi lido depois com o plano. Lista vazia quer dizer que está tudo certo."""
    problemas = []
    corpo = _comparavel(lido)
    for m in mudancas:
        onde = {"raiz": corpo, "tags": corpo.get("tags") or {}, "properties": corpo["properties"]}.get(m["onde"])
        item = None
        if onde is None:
            item = next((i for i in corpo["properties"].get(m["onde"], []) if i["name"].lower() == m["nome"].lower()), None)
            onde = (item or {}).get("properties", {})
        nome = "/".join(str(x) for x in (m["onde"], m["nome"], m["campo"]) if x)
        if m["acao"] == "removido" and item:
            problemas.append(f"{nome} deveria ter saído")
        elif m["acao"] == "criado" and not (item and _contem(m["depois"]["properties"], item["properties"])):
            problemas.append(f"{nome} não foi criado como pedido")
        elif m["acao"] == "alterado" and m["depois"] is not None and not _contem(m["depois"], onde.get(m["campo"])):
            problemas.append(f"{nome} não ficou com o valor pedido")
    if antes:
        previstas = {(m["onde"], (m["nome"] or "").lower(), m["campo"]) for m in mudancas}
        for m in comparar(antes, lido):
            if (m["onde"], (m["nome"] or "").lower(), m["campo"]) not in previstas:
                problemas.append(f"{m['onde']}/{m['nome'] or ''}/{m['campo'] or ''} mudou sem estar no pedido")
    return problemas


def trafego(entradas, capacidade):
    """O que o acesso ao endereço deve mostrar depois da mudança. Vazio quando não há acesso a testar."""
    host = (entradas.get("host") or "").lower()
    if capacidade == "adicionar-url":
        return {"esquema": "https", "host": host, "caminho": "/", "resultado": "encaminhado", "servidores": [entradas["ip_backend"]]}
    if capacidade == "remover-url":
        return {"esquema": "https", "host": host, "caminho": "/", "resultado": "sem_rota", "servidores": []}
    if capacidade == "alterar-destino-da-url":
        return {"esquema": "https", "host": host, "caminho": "/", "resultado": "encaminhado", "servidores": sorted(entradas["enderecos_backend"])}
    if capacidade == "adicionar-rota-por-caminho":
        return {"esquema": "https", "host": host, "caminho": entradas["caminho"].replace("*", "teste"), "resultado": "encaminhado",
                "servidores": sorted(entradas["enderecos_backend"])}
    if capacidade == "redirecionar-url":
        return {"esquema": "http", "host": host, "caminho": "/", "resultado": "redirecionado", "servidores": []}
    return {}


def saude(resposta, pool=None):
    """Resume a resposta de backendhealth em uma linha por servidor."""
    linhas = []
    for p in (resposta or {}).get("backendAddressPools", []):
        nome = _nome_ref(p["backendAddressPool"])
        if pool and nome.lower() != pool.lower():
            continue
        for c in p.get("backendHttpSettingsCollection", []):
            linhas += [{"backend_pool": nome, "configuracao_http": _nome_ref(c["backendHttpSettings"]),
                        "servidor": s["address"], "saude": s["health"]} for s in c.get("servers", [])]
    return linhas


class FilterModule:
    def filters(self):
        return {"agw_planejar": planejar, "agw_comparar": comparar, "agw_desfazer": desfazer, "agw_limpar": limpar, "agw_saude": saude,
                "agw_conferir": conferir, "agw_trafego": trafego}
