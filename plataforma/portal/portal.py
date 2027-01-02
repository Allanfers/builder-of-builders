"""Portal de capacidades do córtex. Só para uso local: não tem login."""
import os
import pathlib
from urllib.parse import urlparse

import httpx
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates
from starlette.concurrency import run_in_threadpool
from starlette.middleware.trustedhost import TrustedHostMiddleware

import contratos as ct
from awx import Awx
from banco import Banco

AQUI = pathlib.Path(__file__).parent
ESTADOS = {"enviando": "Enviando", "andando": "Em andamento", "aprovar": "Esperando aprovação", "concluido": "Concluído",
           "recusado": "Recusado", "falhou": "Falhou"}
FINAIS = ("concluido", "recusado", "falhou")
TELA_AWX = os.environ.get("AWX_TELA", "http://127.0.0.1:8081")

banco = Banco(os.environ.get("MYSQL_SENHA", ""))
awx = Awx(os.environ.get("AWX_URL", "http://cortex:30080"), os.environ.get("AWX_SENHA", ""))
DEFINIDOS = ct.carregar(os.environ.get("DADOS", "/dados"))


app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
# Sem login, quem protege é o endereço: recusa nome de site apontado para 127.0.0.1.
app.add_middleware(TrustedHostMiddleware, allowed_hosts=["127.0.0.1", "localhost"])
app.mount("/static", StaticFiles(directory=AQUI / "static"), name="static")
telas = Jinja2Templates(directory=AQUI / "templates")
telas.env.filters["legivel"] = ct.legivel
telas.env.globals.update(TIPOS=ct.TIPOS, ESTADOS=ESTADOS, TELA_AWX=TELA_AWX, pendentes=banco.pendentes)


def contratos():
    """Lê as publicações a cada página: o que acabou de ser publicado aparece sem reiniciar o portal."""
    return ct.juntar(DEFINIDOS, banco.publicadas())


def contrato(chave):
    achado = contratos().get(chave)
    if not achado:
        raise HTTPException(404, "Capacidade não encontrada")
    return achado


def atualizar(pedido):
    """Busca no AWX a situação de um pedido aberto e guarda."""
    if pedido["fluxo_awx"] is None:
        return None
    andamento = awx.acompanhar(pedido["fluxo_awx"])
    if andamento["estado"] != pedido["estado"]:
        banco.mudar(pedido["id"], andamento["estado"])
        pedido["estado"] = andamento["estado"]
    return andamento


@app.get("/")
def catalogo(request: Request):
    for p in banco.abertos():
        try:
            atualizar(p)
        except httpx.HTTPError:
            break   # sem o AWX, vale a última situação conhecida
    grupos = {}
    for c in contratos().values():
        grupos.setdefault((c["dominio"], c["tecnologia"]), []).append(c)
    ordenados = sorted(grupos.items(), key=lambda g: (not any(c["pronta"] for c in g[1]), g[0]))
    return telas.TemplateResponse(request, "catalogo.html", {"grupos": ordenados, "comprovadas": banco.comprovadas()})


def formulario(request, c, valores, erros, codigo=200, aviso=""):
    conhecidos = banco.gateways(c) if any(e["nome"] == "gateway" for e in c["entradas"]) else []
    return telas.TemplateResponse(request, "capacidade.html", {"c": c, "valores": valores, "erros": erros, "aviso": aviso, "conhecidos": conhecidos},
                                  status_code=codigo)


@app.get("/capacidades/{chave:path}")
def ver(request: Request, chave: str):
    return formulario(request, contrato(chave), {}, {})


@app.post("/capacidades/{chave:path}")
async def pedir(request: Request, chave: str):
    origem = request.headers.get("origin")
    if origem and urlparse(origem).netloc != request.headers["host"]:
        raise HTTPException(403, "Pedido vindo de outro site")
    dados = {k: v for k, v in (await request.form()).items() if isinstance(v, str)}
    return await run_in_threadpool(enviar, request, contrato(chave), dados)


def enviar(request, c, dados):
    if not c["pronta"]:
        raise HTTPException(409, "Esta capacidade ainda não foi publicada")
    try:
        entradas, variaveis = ct.variaveis(c, dados)
    except ct.Invalido as exc:
        return formulario(request, c, dados, exc.erros, 422)
    ident = banco.criar(c["chave"], dados["_solicitante"].strip(), dados.get("_informado_por", "").strip(), entradas)
    try:
        banco.enviado(ident, awx.pedir(c, variaveis))
    except (httpx.HTTPError, LookupError) as exc:
        aviso = str(exc) if isinstance(exc, LookupError) else "O AWX não aceitou o pedido. Confira se ele está ligado e tente de novo."
        banco.mudar(ident, "falhou", aviso)
        return formulario(request, c, dados, {}, 502, aviso)
    return RedirectResponse(f"/pedidos/{ident}", 303)


@app.get("/pedidos")
def pedidos(request: Request):
    lista, fora = banco.ultimos(), False
    for p in lista:
        if p["estado"] not in FINAIS and not fora:
            try:
                atualizar(p)
            except httpx.HTTPError:
                fora = True
    return telas.TemplateResponse(request, "pedidos.html", {"pedidos": lista, "contratos": contratos(), "fora": fora})


@app.get("/pedidos/{ident}")
def pedido(request: Request, ident: int):
    p = banco.um(ident)
    if not p:
        raise HTTPException(404, "Pedido não encontrado")
    andamento, resultado, dry_run, gmud, fora = None, None, None, "", False
    try:
        andamento = atualizar(p)
        rodaram = {e["ident"]: e["trabalho"] for e in (andamento or {"etapas": []})["etapas"]
                   if e["ident"] != "aprovar" and e["trabalho"] and e["estado"] in ("concluida", "falhou")}
        if "gmud" in rodaram:
            gmud = awx.gmud(rodaram["gmud"])
        if "simular" in rodaram:
            resultado = awx.resultado(rodaram["simular"])
            dry_run = resultado["json"]
        if "executar" in rodaram:
            resultado = awx.resultado(rodaram["executar"])
    except httpx.HTTPError:
        fora = True
    return telas.TemplateResponse(request, "pedido.html", {
        "p": p, "c": contratos().get(p["capacidade"]), "andamento": andamento, "resultado": resultado, "dry_run": dry_run, "gmud": gmud, "fora": fora,
        "aberto": p["estado"] not in FINAIS})


@app.get("/pedidos/{ident}/dry-run.json")
def dry_run_json(ident: int):
    """O que o Ansible devolveu na simulação, sem nenhum tratamento."""
    p = banco.um(ident)
    andamento = p and p["fluxo_awx"] and awx.acompanhar(p["fluxo_awx"])
    trabalho = next((e["trabalho"] for e in (andamento or {"etapas": []})["etapas"] if e["ident"] == "simular" and e["estado"] == "concluida"), None)
    if not trabalho:
        raise HTTPException(404, "Este pedido não tem dry run concluído")
    return JSONResponse(awx.resultado(trabalho)["json"])


@app.get("/saude")
def saude():
    banco.rodar("select 1")
    return {"ok": True}
