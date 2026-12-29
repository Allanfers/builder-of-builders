# Roteiro de teste das skills

Como testar `criar-capacidade`, `criar-role` e `criar-tecnologia`, e onde anotar o resultado.

## A ideia

A branch principal (`main`) guarda o que foi aprovado. Cada teste acontece em uma branch própria, **criada pela skill**: não é preciso criar uma branch de testes. Se o resultado for ruim, feche o pull request sem fazer merge e nada muda na `main`.

```mermaid
flowchart LR
  A["Merge do PR #4 (skills na main)"] --> B["Pedido em conversa nova"]
  B --> C["Skill cria branch e PR"]
  C --> D{"Ficou bom?"}
  D -->|sim| E["Merge"]
  D -->|não| F["Fecha o PR e ajusta a skill"]
```

## Antes do primeiro teste (uma vez)

1. Faça o merge do [PR #4](https://github.com/Allanfers/builder-of-builders/pull/4).
2. Abra no VS Code a pasta `builder-of-builders`, e não `cortex/`: as skills ficam em `.claude/skills/`, na raiz.
3. Se o comando `gh` falhar com "No version is set for shim", rode `mise use -g gh@2.103.2`.

## Antes de cada teste

```bash
git checkout main && git pull
git status    # deve estar limpo
```

Abra uma conversa nova, para a IA não aproveitar o que foi dito antes.

## Os testes, em ordem

| # | Peça isto | O que deve sair | Depois |
|---|---|---|---|
| 1 | "Crie a capacidade remover-url no Application Gateway." | PR da branch `capacidade-app-gateway-remover-url`, com o `contract.yaml` | Revise e faça o merge: o teste 2 precisa do contrato na `main` |
| 2 | "Crie o role da remover-url." | Código de ensaio em `../ensaio-ansible/`, sem PR, enquanto o `preencher.md` tiver campos vazios | Revise o código. Não há merge |
| 3 | "Crie a tecnologia VNet e suas dependências no domínio Azure." | PR da branch `tecnologia-vnet`, com o `technology.yaml` | Revise, leve as dúvidas ao time e só então faça o merge |

## O que conferir na revisão

- A IA usou a skill e consultou as fontes oficiais, com a versão anotada?
- Onde não há fonte ou padrão da empresa, ficou `a_definir`, sem invenção?
- Ela parou para perguntar quando algo estava `a_confirmar`?
- Teste 1: o rollback remove só o que é da URL e preserva o que é compartilhado?
- Teste 2: cada item do contrato tem uma tarefa no role?
- Teste 3: subnet e peering são sub-recursos, e NSG e route table aparecem só como referência?

Rode antes `python cortex/ferramentas/validar.py`. Ele não sabe se a resposta está certa, só se está completa e coerente: a revisão humana continua obrigatória.

## Se sair errado

Corrija a skill, não só o arquivo gerado: senão o erro volta no próximo pedido. Feche o PR do teste, peça a correção da skill em outro PR, faça o merge e repita o teste.

## Resultados

Meça tempo, erros achados na revisão e correções manuais (T2-VNET-01).

| Data | Teste | Tempo | Erros achados | Correções manuais | PR |
|---|---|---|---|---|---|
| | 1 - remover-url | | | | |
| | 2 - role da remover-url | | | | |
| | 3 - VNet | | | | |

O piloto de 29/12/2026 fez os três com respostas fictícias, em uma conversa só e fora do fluxo de PR por item. Por isso não conta como resultado destes testes: ver `piloto/README.md`, na raiz do repositório.

## Depois dos testes

1. Preencher `.claude/skills/criar-role/preencher.md` com os dados do repositório Ansible.
2. Levar ao time os itens em aberto de [decisoes.md](decisoes.md#em-aberto).
3. Tornar o validador obrigatório para o merge (B0-18).
