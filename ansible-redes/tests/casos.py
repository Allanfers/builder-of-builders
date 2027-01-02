"""Um pedido válido e um inválido para cada capacidade, usados no teste unitário e no fim a fim.

Todos os valores são fictícios. `preparar` lista pedidos que rodam antes, para deixar o gateway no ponto.
"""
from simulador.arm import COFRE, RG

G = "agw-portal-tst-brs-001"
LOJA, PORTAL, NOVO = "loja.exemplo.com.br", "portal.exemplo.com.br", "app.exemplo.com.br"
WAF = f"{RG}/ApplicationGatewayWebApplicationFirewallPolicies/waf-padrao-tst"
TAGS = ["ambiente=tst", "sistema=novo", "centro_de_custo=cc-0000", "dono=squad-conectividade-cloud", "criado_por=cortex"]
NOVO_GW = {"nome": "agw-novo-tst-brs-001", "grupo_de_recursos": "rg-cortex-piloto-tst", "regiao": "brazilsouth",
           "subnet": f"{RG}/virtualNetworks/vnet-portal-tst-brs-001/subnets/snet-agw-novo", "ip_publico": f"{RG}/publicIPAddresses/pip-novo-tst",
           "sku": "Standard_v2", "minimo": 0, "maximo": 2, "tags": TAGS}
ROTA = {"gateway": G, "host": PORTAL, "caminho": "/api/*", "enderecos_backend": ["10.20.2.11"], "porta_backend": 9000}
URL = {"gateway": G, "host": NOVO, "ip_backend": "10.20.3.11", "porta_backend": 8080, "certificado": "cert-exemplo"}

# capacidade: (preparar, pedido válido, o que muda para ficar inválido, quem recusa: formato ou checagem)
CASOS = {
    "adicionar-url": ([], URL, {"ip_backend": "10.20.3.999"}, "formato"),
    "remover-url": ([], {"gateway": G, "host": LOJA}, {"host": "sem ponto"}, "formato"),
    "alterar-destino-da-url": ([], {"gateway": G, "host": PORTAL, "enderecos_backend": ["10.20.4.11", "10.20.4.12"]},
                               {"enderecos_backend": ["10.20.4.999"]}, "checagem"),
    "adicionar-rota-por-caminho": ([], ROTA, {"caminho": "api/*"}, "formato"),
    "remover-rota-por-caminho": ([("adicionar-rota-por-caminho", ROTA)], {"gateway": G, "host": PORTAL, "caminho": "/api/*"},
                                 {"caminho": "api/*"}, "formato"),
    "redirecionar-url": ([], {"gateway": G, "host": PORTAL}, {"url_de_destino": "ftp://x"}, "formato"),
    "reescrever-requisicao": ([], {"gateway": G, "host": PORTAL, "cabecalho": "X-Origem", "valor": "{var_host}"},
                              {"cabecalho": "X Origem"}, "formato"),
    "definir-pagina-de-erro": ([], {"gateway": G, "host": PORTAL, "codigo_http": 502, "url_da_pagina": "https://estatico.exemplo.com.br/502.html"},
                               {"codigo_http": 418}, "checagem"),
    "adicionar-servidor": ([], {"gateway": G, "backend_pool": "pool-loja", "endereco": "10.20.1.12"}, {"endereco": "10.20.1.999"}, "checagem"),
    "retirar-servidor": ([], {"gateway": G, "backend_pool": "pool-comum", "endereco": "10.20.0.12"},
                         {"backend_pool": "pool-loja", "endereco": "10.20.1.11"}, "checagem"),
    "ajustar-comunicacao-com-destino": ([], {"gateway": G, "configuracao_http": "cfg-loja", "tempo_limite": 60, "drenagem_segundos": 30},
                                        {"tempo_limite": 0}, "checagem"),
    "consultar-saude-dos-destinos": ([], {"gateway": G, "backend_pool": "pool-comum"}, {"backend_pool": "nao-existe"}, "checagem"),
    "criar-probe": ([], {"gateway": G, "configuracao_http": "cfg-loja", "caminho": "/saude", "host_da_checagem": LOJA},
                    {"limite_de_falhas": 50}, "checagem"),
    "ajustar-probe": ([], {"gateway": G, "probe": "prb-comum", "intervalo": 15}, {"intervalo": 0}, "checagem"),
    "remover-probe": ([], {"gateway": G, "probe": "prb-comum"}, {"probe": None}, "formato"),
    "instalar-certificado": ([], {"gateway": G, "certificado": "cert-novo", "referencia_cofre": COFRE + "novo"},
                             {"referencia_cofre": "https://exemplo.com.br/cert.pfx"}, "formato"),
    "trocar-certificado-da-url": ([("instalar-certificado", {"gateway": G, "certificado": "cert-novo", "referencia_cofre": COFRE + "novo"})],
                                  {"gateway": G, "host": LOJA, "certificado": "cert-novo"}, {"certificado": "cert-outro"}, "checagem"),
    "remover-certificado": ([], {"gateway": G, "certificado": "cert-outro"}, {"certificado": "cert-exemplo"}, "checagem"),
    "ajustar-politica-tls": ([], {"gateway": G, "politica": "AppGwSslPolicy20220101S"}, {"politica": "AppGwSslPolicy20150501"}, "formato"),
    "associar-politica-de-waf": ([], {"gateway": G, "politica_waf": WAF, "host": LOJA}, {"politica_waf": RG + "/virtualNetworks/x"}, "formato"),
    "ajustar-escala": ([], {"gateway": G, "minimo": 2, "maximo": 10}, {"minimo": 20}, "checagem"),
    "atualizar-tags": ([], {"gateway": G, "tags": ["dono=squad-novo", "projeto=piloto"]}, {"tags": ["dono"]}, "checagem"),
    "criar-gateway": ([], NOVO_GW, {"nome": "gateway-novo"}, "formato"),
    "remover-gateway": ([("criar-gateway", NOVO_GW)], {"gateway": NOVO_GW["nome"], "confirmacao": NOVO_GW["nome"]},
                        {"confirmacao": "outro-nome"}, "checagem"),
    "ligar-ou-desligar-gateway": ([], {"gateway": G, "acao": "desligar", "confirmacao": G}, {"acao": "reiniciar"}, "formato"),
    "ligar-ou-desligar-http2": ([], {"gateway": G, "acao": "desligar"}, {"acao": "reiniciar"}, "formato"),
}
