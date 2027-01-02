"""O formulário do portal aceita o que o contrato aceita, em todas as capacidades com role."""
import pathlib
import sys

import pytest

RAIZ = pathlib.Path(__file__).resolve().parents[2]
sys.path[:0] = [str(pathlib.Path(__file__).parent), str(RAIZ / "ansible-redes/tests")]

import contratos as ct  # noqa: E402
from casos import CASOS  # noqa: E402


@pytest.fixture(scope="module")
def todos():
    definidos = ct.carregar(RAIZ / "cortex")
    return ct.juntar(definidos, [{"contrato": c, "fluxo_awx": 1, "versao": "a" * 40} for c in definidos if c["nome"] in CASOS])


def texto(v):
    if isinstance(v, bool):
        return "sim" if v else "nao"
    return "\n".join(v) if isinstance(v, list) else str(v)


def formulario(entradas):
    return {"_solicitante": "pessoa.ficticia", "_informado_por": "time.ficticio", **{k: texto(v) for k, v in entradas.items() if v is not None}}


def test_catalogo(todos):
    assert {c["nome"] for c in todos.values() if c["pronta"]} == set(CASOS)


def test_vale_o_contrato_publicado(todos):
    """Uma mudança nesta máquina não chega ao formulário antes da publicação."""
    velho = {**todos["azure/app-gateway/remover-url"], "descricao": "versão publicada"}
    junto = ct.juntar(ct.carregar(RAIZ / "cortex"), [{"contrato": velho, "fluxo_awx": 7, "versao": "b" * 40}])
    assert junto["azure/app-gateway/remover-url"]["descricao"] == "versão publicada" and junto["azure/app-gateway/remover-url"]["fluxo_awx"] == 7
    assert not junto["azure/app-gateway/adicionar-url"]["pronta"]


@pytest.mark.parametrize("cap", CASOS)
def test_pedido_valido(todos, cap):
    c, valido = todos["azure/app-gateway/" + cap], CASOS[cap][1]
    entradas, variaveis = ct.variaveis(c, formulario(valido))
    assert entradas == valido
    assert variaveis["capacidade"] == cap and variaveis["azure_app_gateway_comum_solicitante"] == "pessoa.ficticia"


@pytest.mark.parametrize("cap", [c for c in CASOS if CASOS[c][3] == "formato"])
def test_pedido_invalido(todos, cap):
    _, valido, mexe, _ = CASOS[cap]
    with pytest.raises(ct.Invalido) as erro:
        ct.variaveis(todos["azure/app-gateway/" + cap], formulario({**valido, **mexe}))
    assert set(erro.value.erros) <= set(mexe)


def test_recusa_codigo_e_campo_extra(todos):
    c = todos["azure/app-gateway/remover-url"]
    with pytest.raises(ct.Invalido):
        ct.variaveis(c, formulario({"gateway": "{{ lookup('pipe', 'id') }}", "host": "loja.exemplo.com.br"}))
    _, v = ct.variaveis(c, {**formulario(CASOS["remover-url"][1]), "azure_app_gateway_comum_transporte": "azure"})
    assert "azure_app_gateway_comum_transporte" not in v
