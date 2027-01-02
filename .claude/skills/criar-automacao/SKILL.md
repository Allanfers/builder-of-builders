---
name: criar-automacao
description: Leva um pedido de automação do começo ao fim. Descobre se ele é de domínio, tecnologia ou capacidade, mostra o que já existe, cria o que falta (modelo de dados, contrato, role, testes) e publica no AWX e no portal. Use quando alguém pedir uma automação sem dizer a etapa, como "quero automatizar a troca de certificado", ou perguntar "o que já temos de Application Gateway?". Para uma etapa só, use direto criar-tecnologia, criar-capacidade, criar-role ou publicar-capacidade.
---

# Criar automação

Resultado: a capacidade pronta para pedir no portal, com dry run, GMUD e aprovação. Esta skill só conduz; o trabalho de cada etapa está na skill dela.

## 1. Localizar

Rode, na raiz do repositório Git:

```bash
python cortex/ferramentas/situacao.py                     # domínios e tecnologias
python cortex/ferramentas/situacao.py azure/app-gateway   # capacidades, e até onde cada uma chegou
```

Cada capacidade mostra contrato, role e publicação. Compare o pedido com a `intencao`, e não só com o nome.

| O pedido é | Onde está | Próximo passo |
|---|---|---|
| Uma função nova da rede, como CDN | Domínio | Pare e pergunte. Siga `cortex/docs/guia-de-operacao.md` |
| Um serviço ou produto, como VNet | Tecnologia | `criar-tecnologia` |
| Uma ação em algo que existe, ou criar e remover um recurso | Capacidade | `criar-capacidade` |
| Algo que já tem contrato e não tem role | Role | `criar-role` |
| Algo com contrato e role, sem publicação | Publicação | `publicar-capacidade` |
| Algo já publicado | Pronto | Mostre o link do portal e não crie nada |

Diga à pessoa, em poucas linhas, o que existe e o que você vai criar.

## 2. Criar o que falta

Siga nesta ordem, só com as etapas que faltam:

1. **Modelo de dados:** `criar-tecnologia`, ou o passo "Completar o modelo" de `criar-capacidade`. Depois gere as tabelas com `python banco/cortex_banco.py ddl`.
2. **Contrato:** `criar-capacidade`. O `fluxo: padrao` já traz a GMUD.
3. **Role:** `criar-role`, com a lógica no filter plugin e um caso em `ansible-redes/tests/casos.py`.
4. **Testes:** os da seção 5 de `criar-role`, mais o validador.

Abra um só pull request com definição e código, porque aqui tudo está no mesmo repositório. **Pare e espere uma pessoa aceitar.** Você nunca faz o merge.

## 3. Publicar

Com o pull request aceito, use `publicar-capacidade`.

## Limites de hoje

- Só o Application Gateway tem role comum, simulador e coletor. Para outra tecnologia, eles fazem parte do trabalho: avise antes de começar.
- Campo novo em tabela que já existe no banco pede uma migração escrita por uma pessoa. Tabela nova, não.
- Nada fala com ambiente real. Não desligue o dry run fora do simulador.
