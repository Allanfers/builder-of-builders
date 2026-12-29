"""Prova que a resposta digitada na planilha chega ao registro, e que gerar de novo não a apaga."""
import openpyxl
import pytest
import yaml

import inferencias as inf
import planilha


@pytest.fixture
def copia(tmp_path, monkeypatch):
    reg = tmp_path / "inferencias.yaml"
    reg.write_text(inf.REGISTRO.read_text())
    monkeypatch.setattr(inf, "REGISTRO", reg)
    return tmp_path / "p.xlsx"


def responder(caminho, **r):
    wb = openpyxl.load_workbook(caminho)
    for aba in planilha.ABAS.values():
        for linha in wb[aba].iter_rows(min_row=2):
            chave = linha[0].value.replace("-", "_")
            if chave in r:
                linha[planilha.REAL - 1].value = r[chave]
    wb.save(caminho)


def test_ida_e_volta(copia, capsys):
    planilha.gerar(copia)
    responder(copia, INF_DOM_03="time-x", INF_DOM_04="OK", INF_DOM_07="agw-sistema", INF_GCP_10=123)
    planilha.gerar(copia)
    planilha.importar(copia)
    real = {i["id"]: i["valor_real"] for i in yaml.safe_load(inf.REGISTRO.read_text())["inferencias"]}
    assert (real["INF-DOM-03"], real["INF-DOM-04"], real["INF-GCP-10"]) == ("time-x", "tribo-armazenamento", "123")
    assert real["INF-DOM-07"] is None and "Adaptar antes de aplicar -> INF-DOM-07: agw-sistema" in capsys.readouterr().out
    assert real["INF-DOM-01"] is None


def test_todas_as_perguntas_estao_na_planilha_do_repositorio():
    assert set(planilha.respostas(planilha.PLANILHA)) == {i["id"] for i in planilha.registro()}
