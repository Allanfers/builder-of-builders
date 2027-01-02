"""Lê os contratos do córtex e confere um pedido contra eles."""
import pathlib
import re

import yaml

SIMULADO = {"gateway": "agw-portal-tst-brs-001"}   # o gateway que existe no simulador


# Os nomes dos contratos não têm acento. Aqui só muda o que a pessoa lê.
ESCRITA = {"url": "URL", "ip": "IP", "tls": "TLS", "waf": "WAF", "dns": "DNS", "http": "HTTP", "ttl": "TTL", "sku": "SKU", "cdn": "CDN",
           "comunicacao": "comunicação", "politica": "política", "saude": "saúde", "pagina": "página", "requisicao": "requisição",
           "codigo": "código", "cabecalho": "cabeçalho", "configuracao": "configuração", "regiao": "região", "versao": "versão",
           "minimo": "mínimo", "maximo": "máximo", "endereco": "endereço", "enderecos": "endereços", "acao": "ação", "publico": "público",
           "confirmacao": "confirmação", "referencia": "referência"}
TIPOS = {"raiz": "gateway", "properties": "gateway", "tags": "tag",
         "httpListeners": "listener", "requestRoutingRules": "regra", "backendAddressPools": "grupo de destino",
         "backendHttpSettingsCollection": "configuração HTTP", "probes": "probe", "sslCertificates": "certificado",
         "urlPathMaps": "mapa de caminhos", "redirectConfigurations": "redirecionamento", "rewriteRuleSets": "regra de reescrita",
         "frontendPorts": "porta de entrada"}


def legivel(nome):
    texto = " ".join(ESCRITA.get(p, p) for p in nome.replace("-", "_").split("_") if p)
    return texto[:1].upper() + texto[1:]


class Invalido(Exception):
    def __init__(self, erros):
        super().__init__("pedido inválido")
        self.erros = erros


def carregar(raiz):
    contratos = {}
    for p in sorted((raiz / "2-tecnologias").glob("*/*/capacidades/*/contract.yaml")):
        c = yaml.safe_load(p.read_text())
        c["chave"] = f"{c['dominio']}/{c['tecnologia']}/{c['nome']}"
        c["titulo"] = legivel(c["nome"])
        c["pronta"] = (pathlib.Path(raiz) / "roles" / c["execucao"]["role"]).is_dir()
        c["dado_de_fora"] = any(e["fonte"] == "fora_da_fronteira" for e in c["entradas"])
        contratos[c["chave"]] = c
    return contratos


def converter(entrada, bruto):
    """Devolve o valor no tipo do contrato, ou levanta ValueError com a mensagem para a pessoa."""
    bruto = bruto.strip()
    if not bruto:
        if entrada["obrigatoria"]:
            raise ValueError("Preencha este campo.")
        return None
    tipo = entrada["tipo"]
    if tipo == "numero":
        if not re.fullmatch(r"-?\d{1,15}", bruto, re.ASCII):
            raise ValueError("Use só números inteiros.")
        valor = int(bruto)
    elif tipo == "booleano":
        if bruto not in ("sim", "nao"):
            raise ValueError("Escolha sim ou não.")
        valor = bruto == "sim"
    elif tipo == "lista":
        valor = [linha.strip() for linha in bruto.splitlines() if linha.strip()]
    else:
        valor = bruto
    for item in valor if isinstance(valor, list) else [valor]:
        if isinstance(item, str):
            # O Ansible avaliaria estas marcas como código.
            if any(m in item for m in ("{{", "{%", "{#")):
                raise ValueError("O valor não pode ter {{, {% nem {#.")
            if any(ord(x) < 32 for x in item):
                raise ValueError("O valor deve ficar em uma linha só.")
        if entrada.get("formato") and not re.search(entrada["formato"], str(item)):
            raise ValueError(f"Fora do formato. {entrada['descricao']}.")
    return valor


def variaveis(contrato, formulario):
    """Transforma o formulário nas variáveis do role. Só passam nomes que estão no contrato."""
    erros, entradas = {}, {}
    for e in contrato["entradas"]:
        try:
            valor = converter(e, formulario.get(e["nome"], ""))
            if valor is not None:
                entradas[e["nome"]] = valor
        except ValueError as exc:
            erros[e["nome"]] = str(exc)
    pessoas = {"solicitante": True, "informado_por": contrato["dado_de_fora"]}
    for nome, obrigatoria in pessoas.items():
        valor = formulario.get("_" + nome, "").strip()
        if (obrigatoria and not valor) or (valor and not re.fullmatch(r"[\w.@ -]{2,80}", valor)):
            erros["_" + nome] = "Informe um nome, com letras, números, ponto ou espaço."
        pessoas[nome] = valor
    if erros:
        raise Invalido(erros)
    comum = f"{contrato['dominio']}_{contrato['tecnologia']}_comum_".replace("-", "_")
    papel = contrato["execucao"]["role"] + "_"
    return entradas, {"capacidade": contrato["nome"], **{papel + k: v for k, v in entradas.items()},
                      **{comum + k: v for k, v in pessoas.items() if v}}
