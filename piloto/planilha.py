#!/usr/bin/env python3
"""Planilha para uma pessoa preencher os dados reais do piloto.

  planilha.py gerar      cria ou atualiza dados-a-preencher.xlsx, sem perder o que já foi respondido
  planilha.py importar   leva as respostas para o valor_real de inferencias.yaml

Resposta "ok" confirma o que o piloto preencheu. Depois de importar: inferencias.py aplicar.
"""
import argparse
import pathlib
import re
import subprocess
import sys

import openpyxl
import yaml
from openpyxl.formatting.rule import FormulaRule
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter as letra

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import inferencias as inf  # noqa: E402

PLANILHA = inf.REGISTRO.with_name("dados-a-preencher.xlsx")
ABAS = {"dado_ficticio": "Dados fictícios", "decisao_simulada": "Decisões", "escolha_tecnica": "Escolhas técnicas"}
COLUNAS = [("Código", 14), ("Assunto", 20), ("Pergunta", 38), ("O que eu preenchi", 36), ("VALOR REAL", 36), ("Como responder", 36),
           ("Situação", 16), ("Motivo", 42), ("Referência", 44), ("Quem responde", 24), ("Onde preenchi", 58), ("Observação", 28)]
REAL, OBS = 5, 12
OK = {"ok", "confirmado", "sim, está certo"}
LINK = "https://github.com/Allanfers/builder-of-builders/blob/{}/{}#L{}"
FONTE = "Arial"
AMARELO = PatternFill("solid", fgColor="FFFF00")
AZUL = PatternFill("solid", fgColor="1F3864")
FINA = Border(*[Side(style="thin", color="BFBFBF")] * 4)


def registro():
    return yaml.safe_load(inf.REGISTRO.read_text())["inferencias"]


def lido(i):
    return str(i.get("leitura") or i["valor_ficticio"])


def respostas(caminho):
    if not caminho.exists():
        return {}
    wb = openpyxl.load_workbook(caminho)
    achadas = {}
    for aba in ABAS.values():
        for linha in wb[aba].iter_rows(min_row=2, values_only=True):
            if linha[0]:
                achadas[linha[0]] = tuple("" if v is None else str(v).strip() for v in (linha[REAL - 1], linha[OBS - 1]))
    return achadas


def cabecalho(ws, colunas):
    ws.append([c for c, _ in colunas])
    for n, (_, largura) in enumerate(colunas, 1):
        c = ws.cell(1, n)
        c.font, c.fill = Font(name=FONTE, size=10, bold=True, color="FFFFFF"), AZUL
        c.alignment = Alignment(vertical="center", wrap_text=True)
        ws.column_dimensions[letra(n)].width = largura
    ws.row_dimensions[1].height = 26


def texto(c, valor):
    c.value = valor
    if isinstance(valor, str) and valor.startswith("="):
        c.data_type = "s"
    c.font, c.border = Font(name=FONTE, size=10), FINA
    c.alignment = Alignment(vertical="top", wrap_text=True)


def aba_de_perguntas(wb, nome, itens, marcas, antigas):
    ws = wb.create_sheet(nome)
    cabecalho(ws, COLUNAS)
    for n, i in enumerate(sorted(itens, key=lambda x: x["assunto"]), 2):
        onde = [f"{a}:{b}" for a, b, _ in marcas.get(i["id"], [])]
        resumo = onde if len(onde) <= 5 else onde[:4] + [f"e mais {len(onde) - 4}; ver a aba Onde está"]
        real, obs = antigas.get(i["id"], (i.get("valor_real") or "", ""))
        derivado = i["exemplo"].startswith("Não precisa")
        vazio = "Automático" if derivado else "Falta responder"
        situacao = f'=IF(TRIM(E{n})="","{vazio}",IF(OR(LOWER(TRIM(E{n}))="ok",E{n}=D{n}),"Confirmado","Trocar"))'
        valores = [i["id"], i["assunto"], i["pergunta"], lido(i), real or None, i["exemplo"], None, i["motivo"],
                   i["referencia"], i["responde"], "\n".join(resumo), obs or None]
        for col, v in enumerate(valores, 1):
            texto(ws.cell(n, col), v)
        texto(ws.cell(n, 7), None)
        ws.cell(n, 7).value = situacao
        for col in (REAL, OBS):
            ws.cell(n, col).number_format = "@"
        if not derivado:
            ws.cell(n, REAL).fill = AMARELO
        linhas = max(sum(-(-max(len(p), 1) // max(int(COLUNAS[c][1] * 0.95), 1)) for p in str(v or "").split("\n")) for c, v in enumerate(valores))
        ws.row_dimensions[n].height = min(max(linhas, 1) * 13.5 + 4, 400)
    fim = len(itens) + 1
    ws.freeze_panes, ws.auto_filter.ref = "D2", f"A1:{letra(len(COLUNAS))}{fim}"
    for valor, cor in [("Confirmado", "C6EFCE"), ("Trocar", "BDD7EE"), ("Falta responder", "FCE4D6")]:
        ws.conditional_formatting.add(f"G2:G{fim}", FormulaRule(formula=[f'$G2="{valor}"'], fill=PatternFill("solid", bgColor=cor)))
    ws.page_setup.orientation, ws.page_setup.fitToHeight = "landscape", 0
    ws.sheet_properties.pageSetUpPr = openpyxl.worksheet.properties.PageSetupProperties(fitToPage=True)
    ws.print_title_rows = "1:1"
    return fim


def gerar(caminho):
    itens, marcas, antigas = registro(), inf.marcas(inf.RAIZ), respostas(caminho)
    wb = openpyxl.Workbook()
    ini = wb.active
    ini.title = "Comece aqui"
    fins = {c: aba_de_perguntas(wb, aba, [i for i in itens if i["categoria"] == c], marcas, antigas) for c, aba in ABAS.items()}

    onde = wb.create_sheet("Onde está")
    cabecalho(onde, [("Código", 14), ("Arquivo", 80), ("Linha", 9), ("Conteúdo da linha", 100)])
    commit = subprocess.run(["git", "rev-parse", "HEAD"], cwd=inf.RAIZ, capture_output=True, text=True, check=True).stdout.strip()
    n = 1
    for i in itens:
        for arquivo, linha, conteudo in marcas.get(i["id"], []):
            n += 1
            for col, v in enumerate([i["id"], arquivo, linha, conteudo.strip()], 1):
                texto(onde.cell(n, col), v)
            onde.cell(n, 2).hyperlink = LINK.format(commit, arquivo, linha)
            onde.cell(n, 2).font = Font(name=FONTE, size=10, color="0563C1", underline="single")
    onde.freeze_panes, onde.auto_filter.ref = "A2", f"A1:D{n}"

    ini.column_dimensions["A"].width, ini.column_dimensions["B"].width = 26, 22
    for c in "CDE":
        ini.column_dimensions[c].width = 18
    linhas = ["Dados do piloto para trocar pelos reais", None,
              "1. Comece pela aba Dados fictícios. As outras duas são decisões e escolhas técnicas que também supus.",
              "2. Preencha só a coluna amarela, VALOR REAL. Escreva em linguagem simples; a coluna Como responder traz um exemplo.",
              "3. Se o que eu preenchi está certo, escreva ok. Se ainda não sabe, deixe vazio: a marca continua no arquivo.",
              "4. Salve a planilha e peça à IA: \"distribua as respostas da planilha do piloto\".", None,
              "Nunca escreva senha, chave ou certificado, só o nome de onde o segredo está.",
              "O repositório é público. Antes de enviar a planilha preenchida ao GitHub, torne o repositório privado.", None]
    for t in linhas:
        ini.append([t])
    for r in range(1, len(linhas) + 1):
        ini.merge_cells(start_row=r, start_column=1, end_row=r, end_column=5)
        ini.cell(r, 1).font = Font(name=FONTE, size=14 if r == 1 else 10, bold=r in (1, 8, 9), color="C00000" if r in (8, 9) else "000000")
        ini.cell(r, 1).alignment = Alignment(wrap_text=True, vertical="top")
        ini.row_dimensions[r].height = 22 if r == 1 else 28 if linhas[r - 1] else 8
    topo = len(linhas) + 1
    for col, t in enumerate(["Aba", "Falta responder", "Confirmado", "Trocar", "Automático"], 1):
        c = ini.cell(topo, col, t)
        c.font, c.fill, c.border = Font(name=FONTE, size=10, bold=True, color="FFFFFF"), AZUL, FINA
    for r, (cat, aba) in enumerate(ABAS.items(), topo + 1):
        texto(ini.cell(r, 1), aba)
        for col in range(2, 6):
            texto(ini.cell(r, col), None)
            ini.cell(r, col).value = f"=COUNTIF('{aba}'!$G$2:$G${fins[cat]},{letra(col)}${topo})"
    for ws in (ini, onde):
        ws.page_setup.orientation, ws.page_setup.fitToHeight = "landscape", 0
        ws.sheet_properties.pageSetUpPr = openpyxl.worksheet.properties.PageSetupProperties(fitToPage=True)
    wb.save(caminho)
    print(f"{caminho.name}: {len(itens)} perguntas e {n - 1} linhas de arquivo")


def importar(caminho):
    dadas = respostas(caminho)
    texto_yaml = inf.REGISTRO.read_text()
    dados = yaml.safe_load(texto_yaml)
    prontas, adaptar = 0, []
    for i in dados["inferencias"]:
        real = dadas.get(i["id"], ("", ""))[0]
        if not real:
            continue
        if real.lower() in OK or real in (lido(i), str(i["valor_ficticio"])):
            i["valor_real"] = str(i["valor_ficticio"])
        elif i["converter"] or "\n" in real:
            if i.get("valor_real") is None:
                adaptar.append(f"{i['id']}: {real}")
            continue
        else:
            i["valor_real"] = real
        prontas += 1
    comentarios = re.match(r"(?:#.*\n)*", texto_yaml)[0]
    inf.REGISTRO.write_text(comentarios + yaml.safe_dump(dados, allow_unicode=True, sort_keys=False, width=1000))
    print(f"{prontas} respostas levadas para {inf.REGISTRO.name}")
    for a in adaptar:
        print("Adaptar antes de aplicar ->", a)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("acao", choices=["gerar", "importar"])
    {"gerar": gerar, "importar": importar}[ap.parse_args().acao](PLANILHA)


if __name__ == "__main__":
    main()
