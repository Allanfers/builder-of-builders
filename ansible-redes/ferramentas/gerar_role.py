#!/usr/bin/env python3
"""Gera os arquivos de um role que saem direto do contract.yaml, e confere se continuam iguais.

  gerar_role.py --cortex ../cortex             escreve os roles de todas as capacidades
  gerar_role.py --cortex ../cortex --conferir  falha se algum role difere do contrato (MO-04)

O contrato é a fonte: mudou a entrada, gere de novo. A lógica fica em plugins/filter.
"""
import argparse
import pathlib
import sys

import yaml

TIPOS = {"texto": "str", "numero": "int", "booleano": "bool", "lista": "list"}
AVISO = "# Gerado a partir do contract.yaml por ferramentas/gerar_role.py. Não edite aqui.\n"


def aspas(texto):
    return "'" + str(texto).replace("'", "''") + "'"


def arquivos(c, rel):
    role = c["execucao"]["role"]
    comum = f"{c['dominio']}_{c['tecnologia']}_comum".replace("-", "_")
    ent = c["entradas"]
    alvo = "gateway" if any(e["nome"] == "gateway" for e in ent) else "nome"
    fora = any(e["fonte"] == "fora_da_fronteira" for e in ent)
    grupo = any(e["nome"] == "grupo_de_recursos" for e in ent)

    spec = AVISO + f"---\nargument_specs:\n  main:\n    short_description: {aspas(c['descricao'])}\n    options:\n"
    for e in ent:
        spec += (f"      {role}_{e['nome']}:\n        type: {TIPOS[e['tipo']]}\n        required: {str(e['obrigatoria']).lower()}\n"
                 + ("        elements: str\n" if e["tipo"] == "lista" else "") + f"        description: {aspas(e['descricao'])}\n")

    opcionais = [e for e in ent if not e["obrigatoria"]]
    defaults = AVISO + "---\n" + ("".join(f"{role}_{e['nome']}:   # opcional\n" for e in opcionais) or "{}\n")

    var = AVISO + f"---\n{role}_entradas:\n" + "".join(f"  {e['nome']}: \"{{{{ {role}_{e['nome']} }}}}\"\n" for e in ent)
    formatos = [e for e in ent if "formato" in e]
    var += f"{role}_formatos:" + ("\n" + "".join(f"  {e['nome']}: {aspas(e['formato'])}\n" for e in formatos) if formatos else " {}\n")

    main = AVISO + f"""---
- name: Validar, coletar, conferir, aplicar, verificar e registrar
  ansible.builtin.include_role:
    name: {comum}
  vars:
    {comum}_capacidade: {c['nome']}
    {comum}_gateway: "{{{{ {role}_{alvo} }}}}"
    {comum}_entradas: "{{{{ {role}_entradas }}}}"
    {comum}_formatos: "{{{{ {role}_formatos }}}}"
    {comum}_dado_de_fora: {str(fora).lower()}
""" + (f"    {comum}_grupo_de_recursos: \"{{{{ {role}_grupo_de_recursos }}}}\"\n" if grupo else "")
    meta = AVISO + f"""---
galaxy_info:
  role_name: {role}
  author: squad-conectividade-cloud   # INFERIDO INF-DOM-01
  description: {aspas(c['descricao'])}
  license: proprietary
  min_ansible_version: "2.16"
  platforms:
    - name: GenericLinux
      versions: [all]
dependencies: []
"""
    lista = lambda itens: "\n".join(f"- {i}" for i in itens)
    linhas = "\n".join(f"| `{role}_{e['nome']}` | {e['tipo']} | {'sim' if e['obrigatoria'] else 'não'} | {e['descricao']} |" for e in ent)
    readme = f"""# {role}

{c['descricao']}

Gerado a partir de [`{rel}`](../../../{rel}), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/{comum}`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
{linhas}

Vale também para todas: `{comum}_solicitante`, com quem pediu{f", e `{comum}_informado_por`, com quem informou o dado de outro time" if fora else ""}.

## Altera

{lista(c['execucao']['altera'])}

## Não altera

{lista(c['execucao']['nao_altera'])}

## Desfazer

{c['rollback']['como']}

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade={c['nome']} -e @entradas.yml
```
"""
    return {"README.md": readme, "defaults/main.yml": defaults, "vars/main.yml": var, "meta/main.yml": meta,
            "meta/argument_specs.yml": spec, "tasks/main.yml": main}


def main():
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("--cortex", type=pathlib.Path, required=True)
    a.add_argument("--tecnologia", default="azure/app-gateway")
    a.add_argument("--conferir", action="store_true")
    args = a.parse_args()
    raiz = pathlib.Path(__file__).resolve().parents[1] / "roles"
    erros, esperados = [], set()
    for p in sorted((args.cortex / "2-tecnologias" / args.tecnologia / "capacidades").glob("*/contract.yaml")):
        c = yaml.safe_load(p.read_text())
        esperados.add(c["execucao"]["role"])
        rel = "cortex/" + str(p.relative_to(args.cortex))
        for nome, texto in arquivos(c, rel).items():
            alvo = raiz / c["execucao"]["role"] / nome
            if args.conferir:
                if not alvo.exists() or alvo.read_text() != texto:
                    erros.append(f"{alvo.relative_to(raiz.parent)} difere do contrato")
            else:
                alvo.parent.mkdir(parents=True, exist_ok=True)
                alvo.write_text(texto)
    prefixo = args.tecnologia.replace("/", "_").replace("-", "_") + "_"
    for pasta in sorted(raiz.glob(prefixo + "*")):
        if pasta.name not in esperados | {prefixo + "comum"}:
            erros.append(f"{pasta.name} não tem contrato")
    print("\n".join(erros) or f"{len(esperados)} roles {'conferidos' if args.conferir else 'gerados'}")
    return bool(erros)


if __name__ == "__main__":
    sys.exit(main())
