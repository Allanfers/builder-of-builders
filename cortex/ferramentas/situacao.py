#!/usr/bin/env python3
"""Mostra o que já existe e até onde cada capacidade chegou: contrato, role e publicação.

  situacao.py                      todas as tecnologias
  situacao.py azure/app-gateway    as capacidades de uma delas
  situacao.py --json               tudo, para outra ferramenta ler

Contrato e role vêm dos arquivos desta máquina. A publicação vem do catálogo do portal, se a plataforma estiver ligada.
"""
import argparse
import json
import pathlib
import subprocess
import sys

import yaml

CORTEX = pathlib.Path(__file__).resolve().parents[1]
RAIZ = CORTEX.parent
LEITOR = getattr(yaml, "CSafeLoader", yaml.SafeLoader)


def ler(p):
    return yaml.load(p.read_text(), Loader=LEITOR)


def publicadas():
    """Devolve None se não der para saber. Isso é diferente de nenhuma publicada."""
    sql = "select concat(dominio, '/', tecnologia, '/', capacidade), left(versao, 8) from tb_base__catalogo_publicacoes"
    try:
        r = subprocess.run(["docker", "exec", "cortex-portal", "python", "-c",
                            f"import os; from banco import Banco; [print(*x.values()) for x in Banco(os.environ['MYSQL_SENHA']).rodar(\"{sql}\")]"],
                           capture_output=True, text=True, timeout=20, check=False)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return dict(x.split() for x in r.stdout.splitlines()) if r.returncode == 0 else None


def levantar(no_awx):
    saida = []
    for p in sorted((CORTEX / "1-dominios").glob("*/domain.yaml")):
        d = ler(p)
        for t in d["tecnologias"]:
            pasta = CORTEX / "2-tecnologias" / d["nome"] / t["nome"]
            modelo = ler(pasta / "technology.yaml") if (pasta / "technology.yaml").exists() else None
            caps = []
            for c in (modelo or {}).get("capacidades", []):
                role = f"{d['nome']}_{t['nome']}_{c['nome']}".replace("-", "_")
                caps.append({"nome": c["nome"], "intencao": c["intencao"], "status": c["status"],
                             "contrato": (pasta / "capacidades" / c["nome"] / "contract.yaml").exists(),
                             "role": (RAIZ / "ansible-redes/roles" / role / "tasks/main.yml").exists(),
                             "publicada": None if no_awx is None else no_awx.get(f"{d['nome']}/{t['nome']}/{c['nome']}", "")})
            saida.append({"dominio": d["nome"], "tecnologia": t["nome"], "status": t["status"], "modelo": modelo is not None, "capacidades": caps})
    return saida


def main():
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("tecnologia", nargs="?", help="no formato dominio/tecnologia")
    a.add_argument("--json", action="store_true")
    args = a.parse_args()
    no_awx = publicadas()
    todas = levantar(no_awx)
    if args.tecnologia:
        todas = [t for t in todas if f"{t['dominio']}/{t['tecnologia']}" == args.tecnologia]
        if not todas:
            sys.exit(f"{args.tecnologia} não está na lista de nenhum domínio")
    if args.json:
        print(json.dumps(todas, ensure_ascii=False, indent=1))
        return
    marca = lambda v: "?" if v is None else "sim" if v is True else v or "-"
    if args.tecnologia:
        t = todas[0]
        print(f"{args.tecnologia}: {t['status']}, {'com' if t['modelo'] else 'sem'} technology.yaml\n")
        print(f"{'capacidade':34} {'contrato':9} {'role':5} {'publicada':10} intenção")
        for c in t["capacidades"]:
            print(f"{c['nome']:34} {marca(c['contrato']):9} {marca(c['role']):5} {marca(c['publicada']):10} {c['intencao']}")
    else:
        print(f"{'domínio / tecnologia':44} {'status':14} {'modelo':7} {'capacidades':12} {'contratos':10} {'roles':6} publicadas")
        for t in todas:
            conta = lambda k: sum(bool(c[k]) for c in t["capacidades"])
            print(f"{t['dominio'] + ' / ' + t['tecnologia']:44} {t['status']:14} {marca(t['modelo']):7} {len(t['capacidades']):<12} "
                  f"{conta('contrato'):<10} {conta('role'):<6} {'?' if no_awx is None else conta('publicada')}")
    if no_awx is None:
        print("\n? = a plataforma está desligada ou o catálogo ainda não existe")


if __name__ == "__main__":
    main()
