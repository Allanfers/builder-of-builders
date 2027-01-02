# Córtex

Este repositório é o ponto de entrada de uma fábrica de automações de rede e segurança. Aqui ficam as definições: o que cada automação deve fazer. O código Ansible, que diz como executar, fica em outro repositório.

Objetivo: com um pedido curto, a IA cria uma tecnologia ou uma capacidade nova dentro dos padrões, de forma rastreável e com aprovação humana.

Fase atual: validação da tese. Existem os arquivos de definição em rascunho, o backlog, as skills `criar-automacao`, `criar-tecnologia`, `criar-capacidade` e `publicar-capacidade` e o validador. A skill `criar-role` é um rascunho. Agents e MCPs ainda não existem.

**Nesta branch há dados fictícios.** Toda linha com `INFERIDO INF-...` foi preenchida por suposição em um piloto. Não a use como verdade nem como exemplo de padrão da empresa. A lista está em `piloto/inferencias.yaml`, na raiz do repositório Git.

## Antes de começar

1. Leia `docs/decisoes.md`: o que está decidido, o que é sugestão e o que está em aberto. O motivo de cada decisão está em `docs/adr/`; consulte o ADR nos casos cinzentos.
2. Pedido de automação sem etapa definida, ou dúvida sobre o que já existe: use a skill `criar-automacao`. Ela localiza com `ferramentas/situacao.py` e chama as outras. Para criar só tecnologia ou capacidade, use as skills `criar-tecnologia` e `criar-capacidade`, em `.claude/skills/` na raiz do repositório Git. Para criar domínio, siga `docs/guia-de-operacao.md`.
3. Veja o item correspondente em `backlog/`.
4. Para mexer em uma camada, leia `0-base/estrutura.yaml` e o schema dela em `0-base/schemas/`.

Mapa de leitura do repositório, só se precisar se orientar: `docs/entendimento do projeto.md`.

## Camadas

| Camada | Nome | Arquivo principal | Responde a |
|---|---|---|---|
| 0 | Base do mecanismo | `0-base/` | Que arquivos, campos e regras valem para tudo |
| 1 | Domínio tecnológico | `1-dominios/<dominio>/domain.yaml` | Quais tecnologias estão dentro do domínio e o que vale para todas |
| 2 | Tecnologia | `2-tecnologias/<dominio>/<tecnologia>/technology.yaml` | Que dados guardar, o que gera drift, o que é proibido |
| 3 | Capacidade | `.../<tecnologia>/capacidades/<capacidade>/contract.yaml` | O que entra, o que muda, como conferir e como desfazer |

Cada camada herda da anterior. Quebra de regra só com registro em `overrides.yaml`, com motivo e quem aprovou.

Exemplo de referência: Azure, Application Gateway, `adicionar-url`.

## Regras de modelagem

- **Domínio é uma função**, como CDN ou DNS externo. O fornecedor entra como tecnologia. Exceção: cada cloud é um domínio, e os serviços dela são tecnologias.
- **Existe sozinho: tecnologia. Só existe dentro de outra: sub-recurso.** VNet é tecnologia; subnet é sub-recurso. As capacidades ficam sempre na tecnologia.
- **Todo dado tem dono.** O que é de outro time só é referenciado, nunca modelado.
- **Definições no Git, estado do ambiente no banco de dados.** Não grave estado aqui.

## Como trabalhar

- Toda automação nova segue `0-base/fluxos.yaml`: dry run, GMUD, aprovação de uma pessoa e execução. Não crie capacidade sem `execucao.fluxo`.
- Código Ansible usa só o que já vem no Ansible e filter plugins do time. Nenhuma collection ou pacote da internet (A11).
- Por enquanto nada toca ambiente real. O dry run só é desligado no simulador local (A19).
- Nunca invente. Sem resposta ou sem fonte oficial, use `a_definir` e aponte a lacuna.
- Cite a fonte de cada campo modelado, a partir da lista `fontes` do domínio.
- Antes de entregar, rode `python cortex/ferramentas/validar.py`, da raiz do repositório Git. Se criou tecnologia, inclua-a em `ferramentas/fontes.yaml` e rode também `conferir_fontes.py`.
- Só o time tira um item de `a_confirmar`. Só uma pessoa muda `rascunho` para `definido`.
- Pedido para tecnologia fora da lista do `domain.yaml`: pare e pergunte.
- Tecnologia nova, nesta ordem: fontes oficiais, sub-recursos (`0-base/mapear-sub-recursos.md`), modelo de dados, capacidades (`0-base/mapear-capacidades.md`), confirmação do time.
- Não coloque playbook, role nem filter plugin neste repositório. Para escrevê-los no repositório Ansible, use a skill `criar-role`.
- Nunca grave credencial, chave ou conteúdo de certificado. Só a referência ao cofre.
- Nunca faça merge nem escreva direto na branch principal. Abra pull request para uma pessoa aprovar.
- Ao concluir um item, atualize o status dele em `backlog/`. Decisão nova vira um ADR em `docs/adr/` e ganha uma linha em `docs/decisoes.md`. Todo override em `overrides.yaml` cita o ADR que o justifica.
- A VNet está reservada para testar se a IA cria uma tecnologia sozinha. Só a modele quando alguém pedir, e sempre pela skill `criar-tecnologia`.

## Vocabulário

Use termos técnicos: arquivos de definição, context file, skill, agent, MCP, validador. Não use "molde" nem "instruções" para falar dos arquivos de definição. Escreva em português do Brasil, de forma direta. Sinalize o que não foi verificado.

## Ferramentas

O repositório precisa funcionar no GitHub Copilot e no Claude Code. Regra compartilhada fica neste arquivo, nas skills em `.claude/skills/` (lidas pelos dois) ou nos YAML. Não repita regra em arquivo específico de uma ferramenta.
