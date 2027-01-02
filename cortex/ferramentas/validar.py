#!/usr/bin/env python3
"""Validador do córtex (B0-18): schemas da camada 0 e regras cruzadas de estrutura.yaml.

Uso:
  python cortex/ferramentas/validar.py                  confere como está
  python cortex/ferramentas/validar.py --como-definido  confere como se tudo tivesse status definido
Sai com código 1 se houver erro.
"""
import argparse
import collections
import pathlib
import re
import sys

import jsonschema
import yaml
from referencing import Registry, Resource

LEITOR = getattr(yaml, "CSafeLoader", yaml.SafeLoader)   # o leitor em C é bem mais rápido


def ler_yaml(p):
    return yaml.load(pathlib.Path(p).read_text(), Loader=LEITOR)


SEGREDOS = {
    "chave privada": r"-----BEGIN [A-Z ]*PRIVATE KEY-----",
    "certificado em texto": r"-----BEGIN CERTIFICATE-----",
    "token do GitHub": r"\bgh[pousr]_[A-Za-z0-9]{30,}",
    "chave da AWS": r"\bAKIA[0-9A-Z]{16}\b",
    "senha em claro": r"(?i)\b(password|senha|client_secret|secret_key)\s*[:=]\s*['\"]?[^\s'\"{<]{6,}",
}


class Cortex:
    def __init__(self, raiz, como_definido=False):
        self.raiz = pathlib.Path(raiz)
        self.como_definido = como_definido
        self.erros = []
        self.contagem = collections.Counter()
        self.schemas = {p.name: ler_yaml(p) for p in (self.raiz / "0-base/schemas").glob("*.yaml")}
        self.registro = Registry().with_resources(
            [(nome, Resource.from_contents(s)) for nome, s in self.schemas.items()])
        self.base = [c["nome"] for chave in ("campos", "campos_de_sub_recurso")
                     for c in self._yaml("0-base/campos-obrigatorios.yaml")[chave]]
        self.dominios = self._carrega("1-dominios/*/domain.yaml")
        self.tecnologias = self._carrega("2-tecnologias/*/*/technology.yaml")
        self.fornecedores = {p.stem: (p, ler_yaml(p)) for p in sorted(self.raiz.glob("1-dominios/fornecedores/*.yaml"))}
        self.adrs = {p.name[:4] for p in (self.raiz / "docs/adr").glob("[0-9]*.md")}
        self.contratos = self._carrega("2-tecnologias/*/*/capacidades/*/contract.yaml")

    def _yaml(self, rel):
        return ler_yaml(self.raiz / rel)

    def _carrega(self, padrao):
        achados = {}
        for p in sorted(self.raiz.glob(padrao)):
            partes = p.relative_to(self.raiz).parts
            chave = tuple(x for x in partes[1:-1] if x != "capacidades")
            try:
                achados[chave] = (p, ler_yaml(p))
            except yaml.YAMLError as exc:
                self.erro("YAML", p, str(exc).splitlines()[0])
        return achados

    def erro(self, regra, onde, texto):
        if isinstance(onde, pathlib.Path):
            onde = onde.relative_to(self.raiz)
        self.erros.append((regra, str(onde), texto))

    def exige(self, ok, regra, onde, texto):
        self.contagem[regra] += 1
        if not ok:
            self.erro(regra, onde, texto)

    def definido(self, dados):
        return self.como_definido or dados.get("status") == "definido"

    # Schemas ---------------------------------------------------------------
    def schema(self, nome, p, dados):
        v = jsonschema.Draft202012Validator(self.schemas[nome], registry=self.registro,
                                            format_checker=jsonschema.FormatChecker())
        self.contagem["SCHEMA"] += 1
        for e in v.iter_errors(dados):
            self.erro("SCHEMA", p, f"{'/'.join(map(str, e.absolute_path)) or 'raiz'}: {e.message[:200]}")

    def lacunas(self, dados, caminho=""):
        if isinstance(dados, dict):
            for k, v in dados.items():
                yield from self.lacunas(v, f"{caminho}/{k}")
        elif isinstance(dados, list):
            for i, v in enumerate(dados):
                yield from self.lacunas(v, f"{caminho}/{i}")
        elif isinstance(dados, str) and "a_definir" in dados:
            yield caminho

    # Regras ----------------------------------------------------------------
    def validar(self):
        for (dom,), (p, d) in self.dominios.items():
            self.schema("domain.schema.yaml", p, d)
            self.dominio(dom, p, d)
        for (dom, tec), (p, t) in self.tecnologias.items():
            self.schema("technology.schema.yaml", p, t)
            self.tecnologia(dom, tec, p, t)
        for (dom, tec, cap), (p, c) in self.contratos.items():
            self.schema("contract.schema.yaml", p, c)
            self.contrato(dom, tec, cap, p, c)
        for p in self.raiz.glob("[12]-*/**/overrides.yaml"):
            d = ler_yaml(p)
            self.schema("overrides.schema.yaml", p, d)
            for o in d["overrides"]:
                self.exige(o.get("adr") in self.adrs, "R21", p, f"ADR {o.get('adr')} não existe")
        for nome, (p, f) in self.fornecedores.items():
            self.schema("fornecedor.schema.yaml", p, f)
            self.comuns({"nome": nome}, p, f)
        self.camada_zero()
        self.segredos()
        return self.erros

    def camada_zero(self):
        for schema in self.schemas:
            alvo = self.raiz / "0-base" / schema.replace(".schema", "")
            if alvo.exists():
                dados = ler_yaml(alvo)
                self.schema(schema, alvo, dados)
                self.comuns({}, alvo, dados)
        conexoes = self.raiz / "0-base/conexoes.yaml"
        com_repositorio = {d for r in ler_yaml(conexoes)["repositorios"] for d in r["dominios"]} if conexoes.exists() else set()
        fluxos = {f["nome"]: f for f in ler_yaml(self.raiz / "0-base/fluxos.yaml")["fluxos"]}
        certo = [("capacidade", True), ("comum", "common_gmud"), ("aprovacao", None), ("capacidade", False)]
        for nome, f in fluxos.items():
            # Podem entrar outras etapas comuns no meio, mas nunca outra execução nem outra ordem.
            etapas = [(e["tipo"], e.get("dry_run", e.get("playbook"))) for e in f["etapas"]]
            etapas = [e for e in etapas if e[0] != "comum" or e[1] == "common_gmud"]
            self.exige(etapas == certo, "R25", self.raiz / "0-base/fluxos.yaml", f"{nome} não segue simular, GMUD, aprovar e executar")
        for p, c in self.contratos.values():
            self.exige(c["execucao"].get("fluxo") in fluxos, "R25", p, f"fluxo {c['execucao'].get('fluxo')} não existe")
        for dom in sorted({k[0] for k in self.contratos}):
            self.exige(dom in com_repositorio, "R23", conexoes, f"{dom} tem contrato e não tem repositório declarado")

    def comuns(self, nomes, p, d):
        for campo, valor in nomes.items():
            self.exige(d.get(campo) == valor, "R01", p, f"{campo} é {d.get(campo)!r}, mas a pasta é {valor!r}")
        if self.definido(d):
            faltas = list(self.lacunas(d))
            self.exige(not faltas, "R03", p, f"valores a_definir em {faltas}")

    def dominio(self, dom, p, d):
        self.comuns({"nome": dom}, p, d)
        fora = {o["nome"] for o in d["de_outro_time"]}
        vistos = collections.Counter(t["nome"] for t in d["tecnologias"])
        for t in d["tecnologias"]:
            nome = t["nome"]
            arquivo = self.tecnologias.get((dom, nome))
            self.exige(vistos[nome] == 1, "R09", p, f"{nome} repetida na lista")
            self.exige(nome not in fora, "R09", p, f"{nome} está em tecnologias e em de_outro_time")
            if t["status"] in ("a_confirmar", "planejada"):
                self.exige(arquivo is None, "R10", p, f"{nome} é {t['status']} e já tem pasta")
            else:
                self.exige(arquivo is not None, "R10", p, f"{nome} é {t['status']} e não tem technology.yaml")
            if t["status"] == "habilitada" and arquivo:
                pronta = arquivo[1]["status"] == "definido" and any(
                    c[1]["status"] == "definido" for k, c in self.contratos.items() if k[:2] == (dom, nome))
                self.exige(pronta, "R10", p, f"{nome} é habilitada sem definição e capacidade definidas")
            if self.definido(d):
                self.exige(t["status"] != "a_confirmar", "R15", p, f"{nome} ainda a_confirmar")
        filhos = {s["nome"].replace("_", "-"): k for k, (_, t) in self.tecnologias.items() if k[0] == dom
                  for s in t["sub_recursos"]}
        for t in d["tecnologias"]:
            self.exige(t["nome"] not in filhos, "R12", p, f"{t['nome']} é sub-recurso de {filhos.get(t['nome'])}")

    def tecnologia(self, dom, tec, p, t):
        self.comuns({"nome": tec, "dominio": dom}, p, t)
        dominio = self.dominios.get((dom,))
        self.exige(dominio is not None, "R02", p, f"domínio {dom} não existe")
        d = dominio[1] if dominio else {}
        if t["status"] == "definido":
            self.exige(d.get("status") == "definido", "R04", p, "tecnologia definida em domínio em rascunho")
        lista = {x["nome"] for x in d.get("tecnologias", [])}
        self.exige(tec in lista, "R09", p, "tem pasta e não está em tecnologias no domain.yaml")
        if d:
            tem = "plataforma" in t
            self.exige(tem == (d["tipo"] == "funcao"), "R07", p, "plataforma só existe, e é exigida, em domínio funcao")
        if "fornecedor" in t:
            forn = self.fornecedores.get(t["fornecedor"])
            self.exige(forn is not None and f"{dom}/{tec}" in forn[1]["usado_por"], "R22", p,
                       f"fornecedor {t['fornecedor']} não existe ou não lista {dom}/{tec}")
        fontes = {f["nome"] for f in d.get("fontes", []) + t.get("fontes_adicionais", [])}
        tabelas = collections.Counter()
        for item in [t["modelo"]] + t["sub_recursos"]:
            onde = item.get("nome", "modelo")
            nomes = [c["nome"] for c in item["campos_proprios"]]
            tabelas[item["tabela"]] += 1
            raiz = f"tb_{dom}__{tec}".replace("-", "_")
            certo = rf"{raiz}__rec_[a-z][a-z0-9]*(_[a-z0-9]+)*" if "nome" in item else raiz
            self.exige(re.fullmatch(certo, item["tabela"]) is not None and len(item["tabela"]) <= 60, "R24", p,
                       f"{onde}: tabela {item['tabela']} fora do padrão {raiz}{'__rec_<nome>' if 'nome' in item else ''}")
            self.exige(len(nomes) == len(set(nomes)), "R05", p, f"{onde}: campo repetido")
            for c in item["campos_proprios"]:
                self.exige(c["nome"] not in self.base, "R05", p, f"{onde}: {c['nome']} já é campo obrigatório da base")
                self.exige(c["fonte"]["nome"] in fontes, "R11", p, f"{onde}.{c['nome']}: fonte {c['fonte']['nome']}")
            for c in item["drift"]["comparar"]:
                self.exige(c in nomes, "R06", p, f"{onde}: drift compara {c}, que não existe")
        self.exige(max(tabelas.values()) == 1, "R06", p, f"tabela repetida: {tabelas.most_common(1)}")
        subs = {s["nome"] for s in t["sub_recursos"]}
        pend = {s["nome"]: s["decisao"] for s in t["sub_recursos_pendentes"]}
        self.exige(not subs & set(pend), "R19", p, f"modelado e pendente ao mesmo tempo: {subs & set(pend)}")
        usados = set()
        for c in t["capacidades"]:
            nome, st = c["nome"], c["status"]
            usados |= set(c.get("sub_recursos", []))
            self.exige(set(c.get("sub_recursos", [])) <= subs, "R17", p, f"{nome} cita sub-recurso inexistente")
            self.exige(c["fonte"]["nome"] in fontes, "R11", p, f"{nome}: fonte {c['fonte']['nome']}")
            contrato = self.contratos.get((dom, tec, nome))
            if st in ("a_confirmar", "planejada"):
                self.exige(contrato is None, "R16", p, f"{nome} é {st} e já tem pasta")
            else:
                self.exige(contrato is not None, "R16", p, f"{nome} é {st} e não tem contract.yaml")
                self.exige("falta_modelar" not in c, "R18", p, f"{nome} é {st} e tem falta_modelar")
            if st == "habilitada" and contrato:
                self.exige(contrato[1]["status"] == "definido", "R16", p, f"{nome} habilitada com contrato em rascunho")
            for falta in c.get("falta_modelar", []):
                self.exige(pend.get(falta) == "modelar", "R19", p, f"{nome}: {falta} não está pendente como modelar")
            if contrato:
                self.exige(set(c.get("sub_recursos", [])) == set(contrato[1].get("sub_recursos", [])), "R17", p,
                           f"{nome}: sub_recursos diferentes entre technology.yaml e contract.yaml")
        self.exige(subs <= usados, "R17", p, f"sub-recurso sem capacidade: {sorted(subs - usados)}")
        if self.definido(t):
            abertos = [n for n, dec in pend.items() if dec == "a_confirmar"]
            self.exige(not abertos, "R20", p, f"pendentes a_confirmar: {abertos}")
        pasta = p.parent
        for sobra in pasta.iterdir():
            self.exige(sobra.name in ("technology.yaml", "overrides.yaml", "capacidades"), "R13", p,
                       f"item inesperado na pasta: {sobra.name}")

    def contrato(self, dom, tec, cap, p, c):
        self.comuns({"nome": cap, "dominio": dom, "tecnologia": tec}, p, c)
        par = self.tecnologias.get((dom, tec))
        self.exige(par is not None, "R02", p, f"tecnologia {dom}/{tec} não existe")
        if not par:
            return
        t = par[1]
        if c["status"] == "definido":
            self.exige(t["status"] == "definido", "R04", p, "capacidade definida em tecnologia em rascunho")
        lista = {x["nome"] for x in t["capacidades"]}
        self.exige(cap in lista, "R16", p, "tem pasta e não está em capacidades no technology.yaml")
        subs = {s["nome"] for s in t["sub_recursos"]}
        self.exige(set(c.get("sub_recursos", [])) <= subs, "R14", p, "cita sub-recurso que não está no modelo")
        papel = f"{dom}_{tec}_{cap}".replace("-", "_")
        self.exige(c["execucao"]["role"] == papel, "ROLE", p, f"role deveria ser {papel}")
        nomes = [e["nome"] for e in c["entradas"]]
        self.exige(len(nomes) == len(set(nomes)), "SCHEMA", p, "entrada repetida")

    def segredos(self):
        for p in self.raiz.rglob("*.yaml"):
            texto = p.read_text()
            for nome, rx in SEGREDOS.items():
                self.exige(not re.search(rx, texto), "SEGREDO", p, f"parece conter {nome}")


def main():
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("--raiz", default=pathlib.Path(__file__).resolve().parents[1])
    a.add_argument("--como-definido", action="store_true",
                   help="aplica também as regras que só valem com status definido (R03, R15 e R20)")
    args = a.parse_args()
    c = Cortex(args.raiz, args.como_definido)
    erros = c.validar()
    for regra, onde, texto in erros:
        print(f"ERRO {regra} {onde}: {texto}")
    print(f"{len(c.dominios)} domínios, {len(c.tecnologias)} tecnologias, {len(c.contratos)} contratos, "
          f"{sum(c.contagem.values())} checagens, {len(erros)} erros")
    return 1 if erros else 0


if __name__ == "__main__":
    sys.exit(main())
