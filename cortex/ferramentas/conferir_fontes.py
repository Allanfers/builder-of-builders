#!/usr/bin/env python3
"""Confere se cada campo citado no technology.yaml existe na especificação oficial.

Baixa as especificações listadas em fontes.yaml (precisa de internet) e resolve o caminho de cada `fonte.campo`.
Também avisa quando a especificação marca como somente leitura um campo que gera drift.

Caminhos aceitos: `properties.x[].name` a partir do recurso, ou `Tipo.properties.x` a partir de um tipo.
"""
import argparse
import json
import pathlib
import re
import sys
import tempfile
import urllib.parse
import urllib.request

import yaml

RAIZ = pathlib.Path(__file__).resolve().parents[1]


class Especificacao:
    def __init__(self, cache, clones=()):
        self.cache, self.abertos = pathlib.Path(cache), {}
        self.clones = [c.split("=", 1) for c in clones]

    def abrir(self, url):
        if url not in self.abertos:
            local = next((pathlib.Path(d) / url.removeprefix(i).lstrip("/") for i, d in self.clones if url.startswith(i)), None)
            arquivo = local or self.cache / re.sub(r"[^A-Za-z0-9.]+", "_", url)[-180:]
            if not arquivo.exists():
                with urllib.request.urlopen(url, timeout=60) as r:
                    arquivo.write_bytes(r.read())
            texto = arquivo.read_text()
            self.abertos[url] = json.loads(texto) if texto.lstrip()[:1] == "{" else texto
        return self.abertos[url]

    def tipos(self, url):
        doc = self.abrir(url)
        return doc.get("definitions") or doc.get("schemas") or doc.get("components", {}).get("schemas", {})

    def seguir(self, no, url):
        while isinstance(no, dict) and "$ref" in no:
            alvo, _, dentro = no["$ref"].partition("#")
            if not dentro:   # discovery do Google: o $ref é só o nome do tipo
                return self.tipos(url)[no["$ref"]], url
            url = urllib.parse.urljoin(url, alvo) if alvo else url
            atual = self.abrir(url)
            for parte in dentro.strip("/").split("/"):
                atual = atual[parte.replace("~1", "/").replace("~0", "~")]
            irmaos = {k: v for k, v in no.items() if k != "$ref"}
            no = {**atual, **irmaos} if irmaos.get("readOnly") else atual
        return no, url

    def filho(self, no, nome, url):
        no, url = self.seguir(no, url)
        if nome in no.get("properties", {}):
            return no["properties"][nome], url
        for parte in [p for k in ("allOf", "oneOf", "anyOf") for p in no.get(k, [])]:
            achado = self.filho(parte, nome, url)
            if achado:
                return achado
        return None

    def caminho(self, no, partes, url):
        """Devolve o nó final, ou o nome da parte que não existe."""
        leitura = False
        for parte in partes:
            lista = parte.endswith("[]")
            achado = self.filho(no, parte.removesuffix("[]"), url)
            if not achado:
                return parte, False
            no, url = achado
            leitura |= bool(no.get("readOnly"))
            resolvido, u2 = self.seguir(no, url)
            leitura |= bool(resolvido.get("readOnly")) and "$ref" in no
            leitura |= str(no.get("description", "")).startswith("[Output Only]")   # como o Google marca
            if lista:
                if resolvido.get("type") != "array":
                    return f"{parte} não é lista", False
                no, url = resolvido["items"], u2
        return None, leitura


def conferir_operacao(esp, ref, campo):
    """`GET /caminho > a.b[].c`: a resposta 200; `POST /caminho > a.b`: o corpo do pedido."""
    pedido, _, resto = campo.partition(" > ")
    metodo, _, rota = pedido.partition(" ")
    op = esp.abrir(ref["endereco"])["paths"].get(rota, {}).get(metodo.lower())
    if not op:
        return f"{pedido} não existe", False
    url = ref["endereco"]
    base, url = esp.seguir(op["responses"]["200"] if metodo == "GET" else op["requestBody"], url)
    return esp.caminho(next(iter(base["content"].values()))["schema"], resto.split("."), url)


def conferir_campo(esp, ref, campo):
    if ref.get("formato") == "gramatica":
        texto = esp.abrir(ref["endereco"])
        return (None if re.search(rf"^(\t{re.escape(campo)}[ ;]|{re.escape(campo)} )", texto, re.M) else campo), False
    if ref.get("formato") == "modulo":   # opções na documentação de um módulo Ansible
        doc = re.search(r'^DOCUMENTATION = r?"""\n(.*?)^"""', esp.abrir(ref["endereco"]), re.M | re.S)
        return (None if campo in yaml.safe_load(doc[1])["options"] else campo), False
    if " > " in campo:
        return conferir_operacao(esp, ref, campo)
    partes = campo.split(".")
    tipos = esp.tipos(ref["endereco"])
    inicio = partes.pop(0) if partes[0] in tipos and len(partes) > 1 else ref["raiz"]
    return esp.caminho(tipos[inicio], partes, ref["endereco"])


def main():
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("tecnologias", nargs="*", help="como azure/vnet; vazio confere todas")
    a.add_argument("--cache", help="pasta para guardar o que foi baixado")
    a.add_argument("--clone", action="append", default=[], metavar="ENDERECO=PASTA",
                   help="usa um clone local no lugar do endereço que começa assim; serve sem internet ou com limite de downloads")
    args = a.parse_args()
    refs = yaml.safe_load((RAIZ / "ferramentas/fontes.yaml").read_text())["tecnologias"]
    esp = Especificacao(args.cache or tempfile.mkdtemp(), args.clone)
    total = erros = avisos = sem = 0
    for p in sorted((RAIZ / "2-tecnologias").glob("*/*/technology.yaml")):
        nome = "/".join(p.parts[-3:-1])
        if args.tecnologias and nome not in args.tecnologias:
            continue
        t = yaml.safe_load(p.read_text())
        listas = refs.get(nome)
        if not listas:
            print(f"ERRO {nome}: sem entrada em fontes.yaml")
            erros += 1
            continue
        listas = {r["fonte"]: r for r in (listas if isinstance(listas, list) else [listas])}
        for item in [t["modelo"]] + t["sub_recursos"]:
            for c in item["campos_proprios"]:
                onde = f"{nome} {item.get('nome', 'modelo')}.{c['nome']}"
                ref = listas.get(c["fonte"]["nome"])
                if not ref or c["fonte"]["campo"] == "a_definir":
                    print(f"SEM CONFERÊNCIA {onde}: {c['fonte']['nome']} não tem especificação que a ferramenta leia")
                    sem += 1
                    continue
                total += 1
                falta, leitura = conferir_campo(esp, ref, c["fonte"]["campo"])
                if falta:
                    erros += 1
                    print(f"ERRO {onde}: {c['fonte']['campo']} não existe (parou em {falta})")
                elif leitura and c["nome"] in item["drift"]["comparar"]:
                    avisos += 1
                    print(f"AVISO {onde}: é somente leitura e está em drift.comparar")
    print(f"{total} campos conferidos na especificação, {erros} erros, {avisos} avisos, {sem} sem conferência")
    return 1 if erros else 0


if __name__ == "__main__":
    sys.exit(main())
