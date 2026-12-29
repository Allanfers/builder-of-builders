#!/usr/bin/env python3
"""Compara o que o piloto preencheu por inferência com os dados reais.

  inferencias.py listar [--categoria C] [--responde TEXTO] [--pendentes]   cada suposição, com arquivo e linha
  inferencias.py conferir                    toda marca no código tem registro, e todo registro tem marca
  inferencias.py aplicar [--gravar]          troca o fictício pelo valor_real preenchido e tira a marca

Sem --gravar, aplicar só mostra o que mudaria.
"""
import argparse
import collections
import pathlib
import re
import subprocess
import sys

import yaml

RAIZ = pathlib.Path(__file__).resolve().parent.parent
REGISTRO = pathlib.Path(__file__).with_name("inferencias.yaml")
CODIGO = r"INF-[A-Z]+-\d+"
MARCA = re.compile(rf"\s*(?:<!--|#|--) INFERIDO ({CODIGO})\b(?:\s*-->)?")


def arquivos(raiz):
    saida = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=raiz, capture_output=True, text=True, check=True).stdout
    for nome in sorted(set(saida.splitlines())):
        p = raiz / nome
        if p.is_file() and not nome.startswith("piloto/"):
            try:
                yield nome, p.read_text()
            except UnicodeDecodeError:
                continue


def marcas(raiz):
    achadas = collections.defaultdict(list)
    for nome, texto in arquivos(raiz):
        for n, linha in enumerate(texto.splitlines(), 1):
            for m in MARCA.finditer(linha):
                achadas[m[1]].append((nome, n, linha))
            if len(re.findall(rf"INFERIDO {CODIGO}", linha)) != len(MARCA.findall(linha)):
                sys.exit(f"{nome}:{n}: marca fora do formato, e aplicar não a acharia")
    return achadas


def conferir(itens, achadas):
    erros = [f"{c}: marca em {l[0][0]}:{l[0][1]} sem registro" for c, l in achadas.items() if c not in itens]
    for c, i in itens.items():
        real = i.get("valor_real")
        if c not in achadas:
            if real is None:
                erros.append(f"{c}: registrada e sem marca em nenhum arquivo")
            continue
        for nome, n, linha in achadas[c]:
            if str(i["valor_ficticio"]) not in linha:
                erros.append(f"{c}: {nome}:{n} não contém {i['valor_ficticio']!r}")
    return erros


def trocar(linha, codigo, ficticio, real):
    """Troca o valor na linha e tira a marca. None se o valor não estiver lá."""
    if ficticio not in linha:
        return None
    sem = MARCA.sub(lambda m: "" if m[1] == codigo else m[0], linha)
    return sem.replace(ficticio, real)


def aplicar(raiz, itens, achadas, gravar):
    manuais, mudou = [], 0
    for c, i in itens.items():
        real = i.get("valor_real")
        if real is None:
            continue
        for nome, n, linha in achadas.get(c, []):
            p = raiz / nome
            linhas = p.read_text().split("\n")
            nova = trocar(linhas[n - 1], c, str(i["valor_ficticio"]), str(real))
            if nova is None:
                manuais.append(f"{c}: {nome}:{n}")
                continue
            print(f"{nome}:{n}\n  - {linhas[n - 1].strip()}\n  + {nova.strip()}")
            mudou += 1
            if gravar:
                linhas[n - 1] = nova
                p.write_text("\n".join(linhas))
        if i["categoria"] == "dado_ficticio" and str(real) != str(i["valor_ficticio"]) and len(str(i["valor_ficticio"])) > 5:
            marcadas = {(a, b) for a, b, _ in achadas.get(c, [])}
            for nome, texto in arquivos(raiz):
                for n, linha in enumerate(texto.splitlines(), 1):
                    if str(i["valor_ficticio"]) in linha and (nome, n) not in marcadas:
                        manuais.append(f"{c}: o valor também aparece em {nome}:{n}")
    print(f"\n{mudou} linhas {'alteradas' if gravar else 'mudariam'}")
    for m in sorted(set(manuais)):
        print("Confira à mão ->", m)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("acao", choices=["listar", "conferir", "aplicar"])
    ap.add_argument("--categoria", choices=["dado_ficticio", "decisao_simulada", "escolha_tecnica"])
    ap.add_argument("--responde", default="")
    ap.add_argument("--pendentes", action="store_true")
    ap.add_argument("--gravar", action="store_true")
    ap.add_argument("--raiz", type=pathlib.Path, default=RAIZ, help=argparse.SUPPRESS)
    a = ap.parse_args()
    registro = a.raiz / REGISTRO.relative_to(RAIZ)
    itens = {i["id"]: i for i in yaml.safe_load(registro.read_text())["inferencias"]}
    achadas = marcas(a.raiz)
    if a.acao == "aplicar":
        return aplicar(a.raiz, itens, achadas, a.gravar)
    if a.acao == "conferir":
        erros = conferir(itens, achadas)
        print("\n".join(erros + [f"{len(itens)} inferências, {sum(map(len, achadas.values()))} marcas, {len(erros)} erros"]))
        return sys.exit(bool(erros))
    for c, i in itens.items():
        if (a.categoria and i["categoria"] != a.categoria) or a.responde.lower() not in i["responde"].lower():
            continue
        if a.pendentes and i.get("valor_real") is not None:
            continue
        print(f"{c} [{i['categoria']}] {i['pergunta']}\n  fictício: {i['valor_ficticio']}\n  real:     {i.get('valor_real') or '(vazio)'}")
        for nome, n, _ in achadas.get(c, []):
            print(f"  {nome}:{n}")


if __name__ == "__main__":
    main()
