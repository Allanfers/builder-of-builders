#!/usr/bin/env python3
"""Roda cada capacidade com ansible-playbook contra o simulador, nos cenários do contract.yaml.

  rodar.py                      todas as capacidades
  rodar.py --parte 1/2          metade delas, para dividir em dois processos
  rodar.py remover-url          só as citadas

Cenários: dry run, trava de ambiente e GMUD, caminho feliz, idempotência, entrada inválida e rollback.
"""
import argparse
import concurrent.futures
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time

RAIZ = pathlib.Path(__file__).resolve().parents[2]
sys.path[:0] = [str(RAIZ / "tests"), str(RAIZ / "plugins/filter")]

import azure_app_gateway as agw  # noqa: E402
from casos import CASOS, G  # noqa: E402
from simulador import arm  # noqa: E402

COMUM = "azure_app_gateway_comum_"


class Bancada:
    """Um simulador próprio por cenário, para nada vazar de um para outro."""

    def __init__(self, registro):
        self.nuvem = arm.Nuvem()
        arm.semear(self.nuvem, G)
        self.http, self.endereco = arm.servidor(self.nuvem)
        self.registro = registro

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self.http.shutdown()
        self.http.server_close()

    def estado(self):
        """Tudo o que está na nuvem. A ordem entre itens com nome não tem efeito na v2, que usa prioridade."""
        fotos = {}
        for r, c in self.nuvem.recursos.items():
            foto = agw._comparavel({k: v for k, v in c.items() if k[0] != "_"})
            for colecao in agw.COLECOES.values():
                foto["properties"].get(colecao, []).sort(key=lambda i: i["name"])
            fotos[r], fotos[r + "#"] = foto, c["properties"]["operationalState"]
        return fotos

    def rodar(self, cap, entradas, *extra, **troca):
        papel = "azure_app_gateway_" + cap.replace("-", "_") + "_"
        variaveis = {"capacidade": cap, COMUM + "transporte": "simulado", COMUM + "endereco_simulador": self.endereco,
                     COMUM + "registro_em": "arquivo", COMUM + "pasta_registro": str(self.registro), COMUM + "solicitante": "pessoa.ficticia",
                     COMUM + "informado_por": "time.ficticio", COMUM + "espera_segundos": 0,
                     COMUM + "dry_run": False, COMUM + "gmud": "GMUD-DE-TESTE", **{COMUM + k: v for k, v in troca.items()},
                     **{papel + k: v for k, v in entradas.items() if v is not None}}
        with tempfile.NamedTemporaryFile("w", suffix=".json") as f:
            json.dump({k: v for k, v in variaveis.items() if v is not None}, f)
            f.flush()
            r = subprocess.run([str(pathlib.Path(sys.executable).with_name("ansible-playbook")), "playbooks/azure_app_gateway.yml", "-e", "@" + f.name, *extra],
                               cwd=RAIZ, capture_output=True, text=True, timeout=300, check=False,
                               env={**os.environ, "ANSIBLE_NOCOLOR": "1", "PYTHONWARNINGS": "ignore"})
        m = re.search(r"ok=\d+\s+changed=(\d+).*failed=(\d+)", r.stdout)
        return r.returncode, int(m[1]) if m else -1, r.stdout + r.stderr


def cenario(cap, nome, registro):
    preparar, valido, mexe, _ = CASOS[cap]
    leitura = cap == "consultar-saude-dos-destinos"
    with Bancada(registro) as b:
        for passo, entradas in preparar:
            rc, _, saida = b.rodar(passo, entradas)
            assert rc == 0, "preparação falhou\n" + saida
        antes, gravou = b.estado(), b.nuvem.gravacoes
        if nome == "simulação":
            # O padrão do role, sem dizer nada, tem de ser dry run. O --check vale mesmo com o dry run desligado.
            for nome, como in (("padrão", {"dry_run": None}), ("--check", {})):
                rc, mudou, saida = b.rodar(cap, valido, *(["--check"] if nome == "--check" else []), **como)
                assert rc == 0, saida
                assert (mudou > 0) != leitura, f"changed={mudou} em {nome}\n" + saida
                assert "dry_run: true" in saida, saida
                assert b.nuvem.gravacoes == gravou and b.estado() == antes, f"{nome} gravou"
        elif nome == "trava de ambiente e GMUD":
            for troca, motivo in (({"transporte": "azure"}, "Nenhum ambiente real é alterado"), ({"gmud": ""}, "Falta a GMUD")):
                rc, _, saida = b.rodar(cap, valido, **troca)
                assert rc != 0 and motivo in saida, saida
            assert b.nuvem.gravacoes == gravou and b.estado() == antes, "gravou sem GMUD ou fora do simulador"
        elif nome == "caminho feliz e idempotência":
            rc, mudou, saida = b.rodar(cap, valido)
            assert rc == 0, saida
            assert (mudou > 0) != leitura and (b.estado() != antes) != leitura, f"changed={mudou}\n" + saida
            meio, gravou = b.estado(), b.nuvem.gravacoes
            rc, mudou, saida = b.rodar(cap, valido)
            assert rc == 0 and mudou == 0, f"segunda execução: rc={rc} changed={mudou}\n" + saida
            assert b.nuvem.gravacoes == gravou and b.estado() == meio, "a segunda execução gravou"
        elif nome == "entrada inválida":
            rc, _, saida = b.rodar(cap, {**valido, **mexe})
            assert rc != 0, "aceitou o pedido inválido\n" + saida
            assert "undefined" not in saida and "Traceback" not in saida, saida
            assert b.nuvem.gravacoes == gravou and b.estado() == antes, "gravou com pedido inválido"
        elif nome == "rollback":
            if leitura:
                return "não se aplica"
            if cap in ("atualizar-tags", "remover-gateway", "ligar-ou-desligar-gateway"):
                b.nuvem.falhar_conferencia = True
            else:
                b.nuvem.falhas = ["terminar_em_erro"]
            rc, _, saida = b.rodar(cap, valido)
            assert rc != 0 and "foi desfeita" in saida, saida
            assert b.nuvem.gravacoes > gravou + 1, "não houve mudança seguida de volta\n" + saida
            assert b.estado() == antes, "o estado não voltou ao de antes\n" + json.dumps(
                [agw.comparar(antes.get(r), c) for r, c in b.estado().items() if r[-1] != "#"], ensure_ascii=False)
    return "ok"


CENARIOS = ["simulação", "trava de ambiente e GMUD", "caminho feliz e idempotência", "entrada inválida", "rollback"]


def main():
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("capacidades", nargs="*")
    a.add_argument("--parte", default="1/1")
    a.add_argument("--processos", type=int, default=6)
    a.add_argument("--registro", type=pathlib.Path)
    a.add_argument("--resultado", type=pathlib.Path)
    args = a.parse_args()
    n, de = map(int, args.parte.split("/"))
    caps = args.capacidades or list(CASOS)[n - 1::de]
    registro = args.registro or pathlib.Path(tempfile.mkdtemp(prefix="registro-"))
    inicio, linhas = time.time(), []
    with concurrent.futures.ThreadPoolExecutor(args.processos) as ex:
        futuros = {ex.submit(cenario, c, s, registro): (c, s) for c in caps for s in CENARIOS}
        for f in concurrent.futures.as_completed(futuros):
            c, s = futuros[f]
            try:
                linhas.append((c, s, f.result(), ""))
            except AssertionError as exc:
                linhas.append((c, s, "FALHOU", str(exc)))
    linhas.sort()
    ruins = [x for x in linhas if x[2] == "FALHOU"]
    for c, s, _, erro in ruins:
        print(f"FALHOU {c} / {s}\n{erro[-2500:]}\n")
    if args.resultado:
        args.resultado.write_text(json.dumps([x[:3] for x in linhas], ensure_ascii=False, indent=1))
    print(f"{len(caps)} capacidades, {len(linhas)} cenários, {len(ruins)} falhas, {time.time() - inicio:.0f}s")
    return bool(ruins)


if __name__ == "__main__":
    sys.exit(main())
