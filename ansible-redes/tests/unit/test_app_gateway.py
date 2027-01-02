"""Testes dos filter plugins contra o simulador em memória e contra os contratos do córtex."""
import copy
import pathlib

import azure_app_gateway as agw
import pytest
import yaml
from casos import CASOS, G, LOJA, NOVO, PORTAL, ROTA, URL
from simulador import arm

CONTRATOS = pathlib.Path(__file__).resolve().parents[3] / "cortex/2-tecnologias/azure/app-gateway/capacidades"
CTX = {"assinatura": arm.SUB, "tags_obrigatorias": ["ambiente", "sistema", "centro_de_custo", "dono", "criado_por"]}


def contrato(cap):
    return yaml.safe_load((CONTRATOS / cap / "contract.yaml").read_text())


def completas(cap, entradas):
    return {e["nome"]: entradas.get(e["nome"]) for e in contrato(cap)["entradas"]}


class Mesa:
    """Aplica planos no simulador, sem Ansible."""

    def __init__(self):
        self.nuvem = arm.Nuvem(leituras_ate_terminar=0)
        arm.semear(self.nuvem, G)

    def rid(self, e):
        return f"{arm.RG}/applicationGateways/{e.get('gateway') or e.get('nome')}"

    def ler(self, e):
        return self.nuvem.ler(self.rid(e)) or {}

    def planejar(self, cap, e, **ctx):
        return agw.planejar(self.ler(e), cap, completas(cap, e), {**CTX, **ctx})

    def aplicar(self, cap, e, **ctx):
        plano = self.planejar(cap, e, **ctx)
        assert all(c["ok"] for c in plano["checagens"]), plano["checagens"]
        rid = self.rid(e)
        if plano["operacao"] in ("put", "criar"):
            self.nuvem.gravar(rid, plano["desejado"])
        elif plano["operacao"] == "patch":
            self.nuvem.recursos[rid.lower()]["tags"] = plano["desejado"]["tags"]
        elif plano["operacao"] == "delete":
            del self.nuvem.recursos[rid.lower()]
        elif plano["operacao"] == "estado":
            self.nuvem.recursos[rid.lower()]["properties"]["operationalState"] = {"ligar": "Running", "desligar": "Stopped"}[e["acao"]]
        self.nuvem.ler(rid)
        return plano


@pytest.fixture
def mesa():
    return Mesa()


def preparada(mesa, cap):
    for passo, entradas in CASOS[cap][0]:
        mesa.aplicar(passo, entradas)
    return CASOS[cap][1]


def test_todo_contrato_tem_funcao_e_caso():
    contratos = {p.name for p in CONTRATOS.iterdir()}
    assert contratos == set(agw.CAPACIDADES) == set(CASOS)


@pytest.mark.parametrize("cap", CASOS)
def test_cada_pre_checagem_do_contrato_e_avaliada(mesa, cap):
    plano = mesa.planejar(cap, preparada(mesa, cap))
    itens = {c["item"] for c in plano["checagens"]}
    assert itens == set(range(1, len(contrato(cap)["pre_checagens"]) + 1))


@pytest.mark.parametrize("cap", CASOS)
def test_so_muda_sub_recurso_declarado_no_contrato(mesa, cap):
    plano = mesa.planejar(cap, preparada(mesa, cap))
    declarados = {agw.COLECOES[s] for s in contrato(cap).get("sub_recursos", [])}
    if cap in ("ajustar-politica-tls", "ajustar-escala", "ligar-ou-desligar-http2"):
        declarados = {"properties"}
    elif cap == "atualizar-tags":
        declarados = {"tags"}
    elif cap in ("criar-gateway",):
        declarados |= {"raiz", "tags", "properties"}
    assert {m["onde"] for m in plano["mudancas"]} <= declarados


@pytest.mark.parametrize("cap", CASOS)
def test_aplica_confere_e_e_idempotente(mesa, cap):
    entradas = preparada(mesa, cap)
    antes = mesa.ler(entradas)
    plano = mesa.aplicar(cap, entradas)
    if plano["operacao"] == "saude":
        return
    depois = mesa.ler(entradas)
    if plano["operacao"] != "delete":
        assert agw.conferir(depois, antes, plano["mudancas"]) == []
    assert mesa.planejar(cap, entradas)["atendido"]


@pytest.mark.parametrize("cap", CASOS)
def test_desfazer_devolve_o_estado_de_antes(mesa, cap):
    entradas = preparada(mesa, cap)
    antes = mesa.ler(entradas)
    plano = mesa.aplicar(cap, entradas)
    if plano["operacao"] not in ("put", "patch"):
        return
    volta = agw.desfazer(mesa.ler(entradas), plano["mudancas"])
    assert agw.comparar(antes, volta) == []
    if plano["operacao"] == "put":
        mesa.nuvem.gravar(mesa.rid(entradas), volta)
        mesa.nuvem.ler(mesa.rid(entradas))
        assert agw.comparar(antes, mesa.ler(entradas)) == []


@pytest.mark.parametrize("cap", [c for c, v in CASOS.items() if v[3] == "checagem"])
def test_pedido_invalido_e_recusado(mesa, cap):
    entradas = {**preparada(mesa, cap), **CASOS[cap][2]}
    plano = mesa.planejar(cap, entradas)
    assert any(not c["ok"] for c in plano["checagens"])
    assert plano["mudancas"] == [] and not plano["atendido"]


def test_desfazer_preserva_o_que_mudou_depois(mesa):
    plano = mesa.aplicar("adicionar-servidor", CASOS["adicionar-servidor"][1])
    mesa.aplicar("adicionar-servidor", {**CASOS["adicionar-servidor"][1], "endereco": "10.20.1.13"})
    mesa.aplicar("adicionar-url", URL)
    volta = agw.desfazer(mesa.ler({"gateway": G}), plano["mudancas"])
    pool = next(p for p in volta["properties"]["backendAddressPools"] if p["name"] == "pool-loja")
    assert [a["ipAddress"] for a in pool["properties"]["backendAddresses"]] == ["10.20.1.11", "10.20.1.13"]
    assert any(i["name"] == "lst-app-exemplo-com-br" for i in volta["properties"]["httpListeners"])


def test_remover_url_preserva_o_compartilhado(mesa):
    plano = mesa.aplicar("remover-url", {"gateway": G, "host": PORTAL})
    p = mesa.ler({"gateway": G})["properties"]
    assert {x["name"] for x in p["backendAddressPools"]} == {"pool-comum", "pool-loja"}
    assert len(plano["avisos"]) == 2


def test_remover_url_leva_mapa_rotas_e_destinos_exclusivos(mesa):
    mesa.aplicar("adicionar-rota-por-caminho", {**ROTA, "host": LOJA})
    mesa.aplicar("remover-url", {"gateway": G, "host": LOJA})
    p = mesa.ler({"gateway": G})["properties"]
    assert p["urlPathMaps"] == [] and [x["name"] for x in p["backendAddressPools"]] == ["pool-comum"]


def test_remover_url_recusa_quando_ha_redirecionamento(mesa):
    mesa.aplicar("redirecionar-url", {"gateway": G, "host": LOJA})
    plano = mesa.planejar("remover-url", {"gateway": G, "host": LOJA})
    assert [c["item"] for c in plano["checagens"] if not c["ok"]] == [3]


def test_segunda_rota_nao_recria_o_mapa(mesa):
    mesa.aplicar("adicionar-rota-por-caminho", ROTA)
    mesa.aplicar("adicionar-rota-por-caminho", {**ROTA, "caminho": "/img/*", "enderecos_backend": ["10.20.2.12"]})
    mesa.aplicar("remover-rota-por-caminho", {"gateway": G, "host": PORTAL, "caminho": "/api/*"})
    trafego = lambda c: mesa.nuvem.trafego(G, "https", PORTAL, c)["servidores"]
    assert trafego("/img/x") == ["10.20.2.12"] and trafego("/api/x") == ["10.20.0.11", "10.20.0.12"]


def test_host_exato_entra_antes_do_curinga(mesa):
    g = agw.Gateway(mesa.ler({"gateway": G}), {}, {})
    assert g.prioridade_livre() == 120
    g.lista("regra")[2]["properties"]["priority"] = 105
    assert g.prioridade_livre() < 105


@pytest.mark.parametrize("cert,trecho", [("cert-antigo", "vale de"), ("cert-outro", "não cobre"), ("sumido", "não está instalado")])
def test_certificado_vencido_errado_ou_ausente(mesa, cert, trecho):
    plano = mesa.planejar("adicionar-url", {**URL, "certificado": cert})
    assert trecho in next(c["mensagem"] for c in plano["checagens"] if c["item"] == 3 and not c["ok"])


def test_divergencia_com_o_banco_pede_confirmacao(mesa):
    assert any(c["item"] == 4 and not c["ok"] for c in mesa.planejar("adicionar-url", URL, ip_no_banco="10.9.9.9")["checagens"])
    assert all(c["ok"] for c in mesa.planejar("adicionar-url", URL, ip_no_banco="10.9.9.9", divergencia_confirmada=True)["checagens"])


def test_mesma_url_com_destino_diferente_e_recusada(mesa):
    mesa.aplicar("adicionar-url", URL)
    plano = mesa.planejar("adicionar-url", {**URL, "ip_backend": "10.20.3.12"})
    assert not plano["atendido"] and any(c["item"] == 2 and not c["ok"] for c in plano["checagens"])


def test_gateway_ocupado_e_recusado(mesa):
    corpo = mesa.ler({"gateway": G})
    corpo["properties"]["provisioningState"] = "Updating"
    for cap in set(CASOS) - {"criar-gateway", "consultar-saude-dos-destinos", "remover-gateway"}:
        plano = agw.planejar(corpo, cap, completas(cap, CASOS[cap][1]), CTX)
        assert [c["ok"] for c in plano["checagens"]] == [False], cap


def test_retirar_exige_drenagem(mesa):
    mesa.aplicar("adicionar-servidor", CASOS["adicionar-servidor"][1])
    plano = mesa.planejar("retirar-servidor", {"gateway": G, "backend_pool": "pool-loja", "endereco": "10.20.1.12"})
    assert [c["item"] for c in plano["checagens"] if not c["ok"]] == [4]


def test_remover_gateway_com_enderecos_e_recusado(mesa):
    plano = mesa.planejar("remover-gateway", {"gateway": G, "confirmacao": G})
    assert [c["item"] for c in plano["checagens"] if not c["ok"]] == [3]


def test_conferir_acusa_mudanca_fora_do_pedido(mesa):
    antes = mesa.ler({"gateway": G})
    mesa.nuvem.falhas = ["estragar_outro"]
    plano = mesa.aplicar("adicionar-url", URL)
    assert any("mudou sem estar no pedido" in p for p in agw.conferir(mesa.ler({"gateway": G}), antes, plano["mudancas"]))


def test_planejar_nao_altera_a_entrada(mesa):
    corpo = mesa.ler({"gateway": G})
    copia = copy.deepcopy(corpo)
    agw.planejar(corpo, "adicionar-url", completas("adicionar-url", URL), CTX)
    assert corpo == copia


def test_listas_vazias_e_item_repetido():
    assert agw.comparar({}, {}) == [] and agw.saude({}) == [] and agw.saude(None) == []
    assert agw._tags([]) == (True, {}) and not agw._tags(["a=1", "a=2"])[0]


def test_url_nova_recebe_trafego(mesa):
    mesa.aplicar("adicionar-url", URL)
    assert mesa.nuvem.trafego(G, "https", NOVO, "/")["servidores"] == ["10.20.3.11"]


def test_desfazer_devolve_a_rota_na_mesma_posicao(mesa):
    for n, c in enumerate(["/api/v1/*", "/api/*", "/*"]):
        mesa.aplicar("adicionar-rota-por-caminho", {**ROTA, "caminho": c, "enderecos_backend": [f"10.20.2.{n + 11}"]})
    antes = mesa.ler({"gateway": G})
    plano = mesa.aplicar("remover-rota-por-caminho", {"gateway": G, "host": PORTAL, "caminho": "/api/v1/*"})
    volta = agw.desfazer(mesa.ler({"gateway": G}), plano["mudancas"])
    rotas = lambda x: [r["properties"]["paths"] for r in x["properties"]["urlPathMaps"][0]["properties"]["pathRules"]]
    assert rotas(volta) == rotas(antes) == [["/api/v1/*"], ["/api/*"], ["/*"]]
