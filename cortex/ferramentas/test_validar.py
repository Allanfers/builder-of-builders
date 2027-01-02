"""Estraga uma cópia das definições, uma regra por vez, e exige que o validador aponte aquela regra."""
import pathlib
import shutil
import sys

import pytest
import yaml

AQUI = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI))

import conferir_fontes as fontes  # noqa: E402
import validar  # noqa: E402

DOM = "1-dominios/azure/domain.yaml"
AGW = "2-tecnologias/azure/app-gateway/"
TEC = AGW + "technology.yaml"
CON = AGW + "capacidades/remover-url/contract.yaml"


@pytest.fixture
def copia(tmp_path):
    for pasta in ("0-base", "1-dominios", "2-tecnologias"):
        shutil.copytree(AQUI.parent / pasta, tmp_path / pasta)
    shutil.copytree(AQUI.parent / "docs/adr", tmp_path / "docs/adr")
    return tmp_path


def regras(raiz, **k):
    return {e[0] for e in validar.Cortex(raiz, **k).validar()}


def mexer(raiz, rel, f):
    p = raiz / rel
    d = yaml.safe_load(p.read_text())
    f(d)
    p.write_text(yaml.safe_dump(d, allow_unicode=True, sort_keys=False))


def cap(t, nome):
    return next(c for c in t["capacidades"] if c["nome"] == nome)


def tec(d, nome):
    return next(t for t in d["tecnologias"] if t["nome"] == nome)


CASOS = {
    "R01": (CON, lambda c: c.update(nome="outro")),
    "R02": (CON, lambda c: None),
    "R04": (CON, lambda c: c.update(status="definido")),
    "R05": (TEC, lambda t: t["modelo"]["campos_proprios"][0].update(nome="id_recurso")),
    "R06": (TEC, lambda t: t["modelo"]["drift"]["comparar"].append("inexistente")),
    "R07": (TEC, lambda t: t.update(plataforma={"identidade": "x", "hierarquia": ["x"], "naming": {"x": "x"}, "tags_obrigatorias": [], "discovery": "x", "ferramenta": "x"})),
    "R09": (DOM, lambda d: d["de_outro_time"].append({"nome": "nsg", "dono": "x"})),
    "R10": (DOM, lambda d: tec(d, "app-gateway").update(status="planejada")),
    "R11": (TEC, lambda t: t["modelo"]["campos_proprios"][0]["fonte"].update(nome="blog")),
    "R12": (DOM, lambda d: d["tecnologias"].append({"nome": "subnet", "status": "planejada", "limite": "x"})),
    "R14": (CON, lambda c: c["sub_recursos"].append("inexistente")),
    "R16": (TEC, lambda t: cap(t, "remover-url").update(status="planejada")),
    "R17": (TEC, lambda t: [c.update(sub_recursos=["regra"]) for c in t["capacidades"] if "sub_recursos" in c]),
    "R18": (TEC, lambda t: cap(t, "remover-url").update(falta_modelar=["perfil_tls"])),
    "R19": (TEC, lambda t: cap(t, "remover-url").update(falta_modelar=["perfil_tls"])),
    "R24": (TEC, lambda t: t["sub_recursos"][0].update(tabela="tb_azure__app_gateway__listeners")),
    "SCHEMA": (CON, lambda c: c.pop("rollback")),
    "ROLE": (CON, lambda c: c["execucao"].update(role="outro")),
    "SEGREDO": (CON, lambda c: c.update(descricao="senha: abc12345xyz")),
}


SEM_GMUD = ("0-base/fluxos.yaml", lambda f: f["fluxos"][0]["etapas"].pop(1))
GMUD_TARDE = ("0-base/fluxos.yaml", lambda f: f["fluxos"][0]["etapas"].append(f["fluxos"][0]["etapas"].pop(1)))
BIND = "2-tecnologias/dns-externo/bind/overrides.yaml"
AKA = "1-dominios/fornecedores/akamai.yaml"


@pytest.mark.parametrize("regra,rel,f", [
    ("R25", *SEM_GMUD),
    ("R25", *GMUD_TARDE),
    ("R25", CON, lambda c: c["execucao"].update(fluxo="outro")),
    ("R21", BIND, lambda o: o["overrides"][0].update(adr="9999")),
    ("R22", AKA, lambda a: a["usado_por"].remove("cdn/akamai-cdn")),
    ("R23", "0-base/conexoes.yaml", lambda c: c["repositorios"][0]["dominios"].remove("gcp")),
    ("R07", "2-tecnologias/cdn/akamai-cdn/technology.yaml", lambda t: t.pop("plataforma")),
    ("SCHEMA", "2-tecnologias/gcp/vpc/technology.yaml", lambda t: t.pop("ciclo_de_mudanca")),
    ("SCHEMA", CON, lambda c: c["execucao"].pop("permissoes"))])
def test_regras_da_0_9(copia, regra, rel, f):
    mexer(copia, rel, f)
    assert regra in regras(copia)


def test_definicoes_atuais_passam(copia):
    assert regras(copia) == set() and regras(copia, como_definido=True) == set()


@pytest.mark.parametrize("regra", CASOS)
def test_regra_e_cobrada(copia, regra):
    rel, f = CASOS[regra]
    if regra == "R02":
        shutil.move(copia / "2-tecnologias/azure/app-gateway/capacidades/remover-url", copia / "2-tecnologias/azure/fantasma/capacidades/x")
    else:
        mexer(copia, rel, f)
    assert regra in regras(copia)


def test_r13_pasta_de_sub_recurso(copia):
    (copia / AGW / "listener").mkdir()
    assert "R13" in regras(copia)


@pytest.mark.parametrize("regra,rel,f", [
    ("R03", CON, lambda c: c.update(descricao="a_definir")),
    ("R15", DOM, lambda d: tec(d, "nsg").update(status="a_confirmar")),
    ("R20", TEC, lambda t: t["sub_recursos_pendentes"][0].update(decisao="a_confirmar"))])
def test_regras_so_de_definido(copia, regra, rel, f):
    mexer(copia, rel, f)
    assert regra not in regras(copia) and regra in regras(copia, como_definido=True)


class Falsa(fontes.Especificacao):
    DOC = {"definitions": {"R": {"allOf": [{"$ref": "#/definitions/B"}], "properties": {"l": {"type": "array", "items": {"$ref": "#/definitions/I"}}}},
                           "B": {"properties": {"name": {"type": "string", "readOnly": True}}}, "I": {"properties": {"a": {"type": "string"}}}}}

    def abrir(self, url):
        return self.DOC


@pytest.mark.parametrize("campo,esperado", [("name", (None, True)), ("l[].a", (None, False)), ("l[].b", ("b", False)),
                                            ("name[]", ("name[] não é lista", False)), ("sumido.x", ("sumido", False)), ("I.a", (None, False))])
def test_caminho_na_especificacao(campo, esperado):
    assert fontes.conferir_campo(Falsa("/tmp"), {"endereco": "x", "raiz": "R"}, campo) == esperado


def test_situacao_bate_com_os_arquivos():
    import situacao
    agw = next(t for t in situacao.levantar({"azure/app-gateway/remover-url": "abc"}) if t["tecnologia"] == "app-gateway")
    caps = {c["nome"]: c for c in agw["capacidades"]}
    assert caps["remover-url"]["contrato"] and caps["remover-url"]["role"] and caps["remover-url"]["publicada"] == "abc"
    assert caps["adicionar-url"]["publicada"] == ""
    assert situacao.levantar(None)[0]["status"]
