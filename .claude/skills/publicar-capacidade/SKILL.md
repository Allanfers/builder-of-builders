---
name: publicar-capacidade
description: Publica no AWX e no portal uma capacidade que já tem contrato e role aceitos no GitHub, e prova com um dry run. Cria o job template e o workflow com GMUD. Use quando alguém pedir para publicar, registrar no AWX ou mostrar no portal uma automação pronta, como "publique a ligar-ou-desligar-http2".
---

# Publicar capacidade

Resultado: um job template e um workflow no AWX, a capacidade no portal e um dry run de prova. Comandos a partir da raiz do repositório Git.

## 1. Conferir

- `python cortex/ferramentas/situacao.py <dominio>/<tecnologia>` mostra contrato e role.
- O pull request foi aceito por uma pessoa no ramo que o AWX lê (`CORTEX_RAMO`, hoje `plataforma-local`). Se não foi, pare. Não envie direto para esse ramo só para publicar.
- A plataforma está ligada: `plataforma/plataforma.sh estado`.

## 2. Publicar

```bash
plataforma/plataforma.sh publicar <dominio>/<tecnologia>/<capacidade>
```

O comando lê a versão do GitHub, e não os arquivos locais. Ele acrescenta ao banco as tabelas que faltam, cria o job template e o workflow de `cortex/0-base/fluxos.yaml` e grava o contrato no catálogo do portal. Se o contrato de outra capacidade publicada mudou, ela é publicada junto.

Não crie nem altere nada à mão no AWX: a próxima publicação desfaz.

## 3. Provar

1. Abra `http://127.0.0.1:8080/capacidades/<dominio>/<tecnologia>/<capacidade>` e faça um pedido com valores de teste.
2. Espere o dry run e a GMUD. A página do pedido mostra o JSON e o número da GMUD.
3. Confira se as mudanças são só as do contrato.
4. **Não aprove.** Quem aprova é uma pessoa, no AWX. Deixe o pedido para ela decidir e avise.

O acesso que publica também consegue aprovar, porque o AWX não separa os dois. Nunca o use para aprovar.

## 4. Entregar

Informe: link do portal, versão publicada, número da GMUD simulada e o que o dry run mostrou. Não mude o status da capacidade para `habilitada`: isso é de uma pessoa.
