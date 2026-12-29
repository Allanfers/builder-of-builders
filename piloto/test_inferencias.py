"""Prova que a troca pelo dado real muda só a linha certa."""
import pathlib
import subprocess
import sys

import yaml

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import inferencias as inf  # noqa: E402


def item(codigo, ficticio, real=None, categoria="dado_ficticio"):
    return {codigo: {"id": codigo, "categoria": categoria, "valor_ficticio": ficticio, "valor_real": real}}


def repo(tmp_path, texto):
    subprocess.run(["git", "init", "-q", str(tmp_path)], check=True)
    (tmp_path / "a.yaml").write_text(texto)
    return tmp_path


def test_troca_e_tira_a_marca(tmp_path, capsys):
    r = repo(tmp_path, "dono: squad-x   # INFERIDO INF-A-01\noutro: squad-x\nb: 1   # INFERIDO INF-A-02\n")
    inf.aplicar(r, item("INF-A-01", "squad-x", "tribo-y"), inf.marcas(r), False)
    assert "squad-x   # INFERIDO" in (r / "a.yaml").read_text()
    inf.aplicar(r, item("INF-A-01", "squad-x", "tribo-y"), inf.marcas(r), True)
    assert (r / "a.yaml").read_text() == "dono: tribo-y\noutro: squad-x\nb: 1   # INFERIDO INF-A-02\n"
    assert "também aparece em a.yaml:2" in capsys.readouterr().out


def test_confirmar_so_tira_a_marca(tmp_path):
    r = repo(tmp_path, "| x | `main` <!-- INFERIDO INF-A-01 --> | y |\n")
    inf.aplicar(r, item("INF-A-01", "main", "main"), inf.marcas(r), True)
    assert (r / "a.yaml").read_text() == "| x | `main` | y |\n"


def test_conferir_acusa_os_tres_erros(tmp_path):
    r = repo(tmp_path, "a: 1   # INFERIDO INF-A-01\nb: 2   # INFERIDO INF-A-02\n")
    itens = {**item("INF-A-01", "9"), **item("INF-A-03", "z")}
    assert [e.split(":")[0] for e in inf.conferir(itens, inf.marcas(r))] == ["INF-A-02", "INF-A-01", "INF-A-03"]
    assert inf.conferir(item("INF-A-03", "z", "w"), {}) == []


def test_registro_atual_bate_com_as_marcas():
    itens = {i["id"]: i for i in yaml.safe_load(inf.REGISTRO.read_text())["inferencias"]}
    assert inf.conferir(itens, inf.marcas(inf.RAIZ)) == []
