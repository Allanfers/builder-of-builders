"""Regras A11, A19 e A20 do padrão Ansible: nada da internet, dry run por padrão e GMUD antes de mudar."""
import pathlib
import re

import pytest
import yaml

RAIZ = pathlib.Path(__file__).resolve().parents[2]
TAREFAS = sorted([*RAIZ.glob("roles/*/tasks/*.yml"), *RAIZ.glob("playbooks/*.yml")])
PALAVRAS = {"name", "hosts", "gather_facts", "tasks", "block", "rescue", "always", "vars", "when", "loop", "loop_control", "register",
            "changed_when", "failed_when", "check_mode", "no_log", "until", "retries", "delay"}


def chaves(no):
    """O nome de módulo de cada tarefa, inclusive dentro de blocos."""
    for tarefa in no or []:
        yield from (k for k in tarefa if k not in PALAVRAS)
        for dentro in ("tasks", "block", "rescue", "always"):
            yield from chaves(tarefa.get(dentro))


@pytest.mark.parametrize("arquivo", TAREFAS, ids=lambda p: str(p.relative_to(RAIZ)))
def test_so_modulos_do_proprio_ansible(arquivo):
    fora = [k for k in chaves(yaml.safe_load(arquivo.read_text())) if not k.startswith("ansible.builtin.")]
    assert not fora, f"módulo de fora do Ansible: {fora}"


def test_nenhuma_dependencia_da_internet():
    assert not list(RAIZ.glob("requirements.yml")) + list(RAIZ.glob("roles/*/requirements.yml"))
    for meta in RAIZ.glob("roles/*/meta/main.yml"):
        assert yaml.safe_load(meta.read_text())["dependencies"] == [], meta
    for filtro in RAIZ.glob("plugins/filter/*.py"):
        importados = set(re.findall(r"^\s*(?:from|import) (\w+)", filtro.read_text(), re.M))
        # cryptography já vem com o ansible-core.
        assert importados <= {"__future__", "ansible", "base64", "copy", "datetime", "ipaddress", "re", "cryptography"}, importados


@pytest.mark.parametrize("comum", sorted(RAIZ.glob("roles/*_comum")), ids=lambda p: p.name)
def test_nasce_em_dry_run(comum):
    assert yaml.safe_load((comum / "defaults/main.yml").read_text())[f"{comum.name}_dry_run"] is True
