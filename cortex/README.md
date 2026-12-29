# Córtex

Repositório de definições da fábrica de automações (rascunho 0.9). Diz o que cada automação deve fazer; o código Ansible fica em outro repositório.

Quer criar algo novo? Comece em [Como usar com IA](#como-usar-com-ia). Primeira vez aqui, ou vai explicar o projeto a alguém? Siga a trilha de leitura em [docs/entendimento do projeto.md](docs/entendimento%20do%20projeto.md).

Quem usa IA começa pelo `AGENTS.md`, que o Copilot e o Claude Code carregam. O `CLAUDE.md` só aponta para ele. Decisões em `docs/decisoes.md`, pendências em `backlog/`.

## Como usar com IA

Este repositório foi desenhado para ser operado por IA. Quem trabalha nele não precisa conhecer as regras em detalhe: a IA lê o repositório, segue as regras e abre o pull request. A pessoa pede, confirma o que só ela pode confirmar e revisa.

**Estado hoje:** é uma hipótese em validação. A IA já tem as regras, o guia e as skills que conduzem cada pedido, testadas só em um piloto com dados fictícios. O validador barra erro de formato e de coerência, mas não sabe se a resposta é verdadeira. Por isso a revisão humana do pull request é obrigatória e, no começo, deve ser atenta.

### Passo a passo

1. Clone o córtex. Hoje, para criar uma capacidade com role, clone também o repositório Ansible. O objetivo é que o córtex seja o único clonado, quando os MCPs existirem.
2. Abra a pasta no VS Code com o GitHub Copilot ou o Claude Code. As duas ferramentas carregam o `AGENTS.md` sozinhas.
3. Escreva o pedido na conversa com a IA, em linguagem simples.
4. A IA segue o `AGENTS.md` e a skill do pedido (`criar-tecnologia` ou `criar-capacidade`), cria os arquivos de definição em `rascunho` e abre o pull request.
5. Você e o time confirmam o que ela não pode decidir e revisam o pull request. Quem aprova é uma pessoa.

### O que pedir

| Você quer | Peça assim |
|---|---|
| Entender o repositório | "Leia o `AGENTS.md` e me explique como este repositório funciona." |
| Entender uma decisão | "Por que o DNS externo e o interno são domínios separados?" |
| Criar um domínio | "Quero começar o domínio DNS externo. Siga o guia de operação." |
| Criar uma tecnologia | "Crie a tecnologia VNet e suas dependências no domínio Azure." |
| Criar uma capacidade | "Crie a capacidade remover-url no Application Gateway." |
| Saber o que fazer | "Quero criar algo novo. Me diga qual fluxo usar e o que preciso confirmar com o time." |

### O que a IA faz e o que continua com você

| A IA faz | Você e o time fazem |
|---|---|
| Lê as regras e as fontes oficiais | Confirmam o que está dentro do domínio (`a_confirmar`) |
| Modela sub-recursos, dados e capacidades a partir da documentação | Confirmam sub-recursos e capacidades |
| Escreve os arquivos de definição em `rascunho` | Mudam `rascunho` para `definido` |
| Marca `a_definir` onde não há fonte, em vez de inventar | Preenchem as lacunas, como naming e tags |
| Abre o pull request | Revisam e aprovam. A IA nunca faz merge |
| Para e pergunta quando o pedido está fora do domínio | Decidem o que fazer com o que sobrou |

### O que ainda não existe

- **Skill** `criar-dominio`: hoje a IA segue o guia.
- **Bloqueio do merge** quando o validador falha: ele já roda no pull request, mas falta ligar a proteção da branch no GitHub.
- **MCPs**: hoje o dev clona os dois repositórios.

Como testar as skills: [docs/roteiro-de-teste.md](docs/roteiro-de-teste.md).

O teste que vai dizer se a hipótese funciona é pedir à IA uma tecnologia nova sem ajuda, a VNet, e medir o retrabalho.

Para o fluxo completo de cada tarefa, com os arquivos que mudam e quem aprova, veja [docs/guia-de-operacao.md](docs/guia-de-operacao.md).

## O que cada camada entrega

| Camada | Arquivo | Responde a | Por que existe |
|---|---|---|---|
| 0 - Base do mecanismo | `0-base/estrutura.yaml` | Que arquivos existem e que regras cruzam as camadas | O validador precisa de uma lista para cobrar. Sem ela, uma tecnologia nova pode nascer incompleta |
| 0 - Base do mecanismo | `0-base/campos-obrigatorios.yaml` | Que campos toda tabela do banco tem | Para o banco não virar um zoológico e para o drift ser comparável entre tecnologias |
| 0 - Base do mecanismo | `0-base/mapear-sub-recursos.md` | Como encontrar na documentação os sub-recursos de uma tecnologia | Para a IA não esquecer partes do recurso, como as listas dentro do Application Gateway |
| 0 - Base do mecanismo | `0-base/mapear-capacidades.md` | Como descobrir as capacidades de uma tecnologia | Para o backlog nascer da documentação do fabricante, e não da memória de quem escreve |
| 1 - Domínio tecnológico | `domain.yaml` | Quais tecnologias estão dentro do domínio, quais fontes consultar e o que vale para todas | Para o domínio ter um roadmap e um limite claros, e para a IA recusar o que está fora |
| 2 - Tecnologia | `technology.yaml` | Que dados guardamos, o que gera drift, que capacidades existem ou virão e o que é proibido | Para cada tecnologia ter um modelo de dados e regras próprias, herdando as do domínio |
| 3 - Capacidade | `contract.yaml` | O que entra, o que muda, como conferir e como desfazer | Para a ação ser previsível: o que a automação faz, como se confere e como se desfaz |
| 1 a 3, só se precisar | `overrides.yaml` | Que regra foi quebrada, por quê e quem aprovou | Para a quebra de regra ser explícita e rastreável, e não um desvio escondido |

Os formatos estão em `0-base/schemas/`. O exemplo preenchido é Azure, Application Gateway e "adicionar URL".

## Lista de tecnologias do domínio

Ao criar um domínio, o primeiro passo é listar todas as tecnologias que estão dentro do domínio, mesmo sem automação.

- `a_confirmar`: falta saber se está dentro do domínio. Não pode ser modelada ainda.
- `planejada`: está dentro do domínio, mas ainda não tem definição. Forma o roadmap da camada 2.
- `em_construcao`: já tem `technology.yaml` em rascunho.
- `habilitada`: está definida e tem ao menos uma capacidade definida.

O que é de outro time fica em `de_outro_time` e só pode ser referenciado. Pedido para algo fora das duas listas deve parar e perguntar.

## Tecnologia, sub-recurso ou capacidade?

| Pergunta | Então é | Exemplo |
|---|---|---|
| Existe sozinho? | Tecnologia | VNet |
| Só existe dentro de outro recurso? | Sub-recurso | Subnet e peering, dentro da VNet |
| É uma ação? | Capacidade da tecnologia | Criar subnet, na VNet |

O sub-recurso tem tabela própria, ligada ao pai, mas não tem pasta nem capacidades próprias. É um ponto de partida: juntar ou separar de outro jeito é permitido, com ADR.

## Fontes oficiais

O domínio lista as fontes na ordem de consulta. As tecnologias herdam a lista e podem acrescentar outras. Cada campo do modelo cita a fonte de onde saiu; sem fonte, fica `a_definir`.

## Status e pendências

- `rascunho`: aceita o valor `a_definir`.
- `definido`: não aceita nenhum `a_definir`.

Assim dá para começar com lacunas visíveis, sem que ninguém, nem a IA, invente a resposta.

## O que mudou na 0.9

- `ferramentas/`: validador (schemas e R01 a R23) e conferidor de fontes, que procura cada campo na especificação do fabricante.
- `technology.yaml`: campos `identificacao`, `integracao`, `ciclo_de_mudanca` e, se houver, `fornecedor`.
- `contract.yaml`: `execucao.permissoes`.
- `1-dominios/fornecedores/`: dados de fornecedor usados por mais de um domínio.
- `0-base/conexoes.yaml` e schemas para todos os arquivos da camada 0.
- Motivos no ADR 0014, ainda proposta.

## O que mudou na 0.8

- `docs/adr/`: 12 ADRs, um por decisão, e `docs/decisoes.md` passou a ser o índice deles.
- `docs/guia-de-operacao.md`: um fluxo para criar domínio, tecnologia e capacidade.
- `docs/entendimento do projeto.md`: trilha de leitura do repositório.
- `0-base/padrao-ansible.yaml` e `.md`: práticas Ansible, com exemplos de segurança. Rascunho, sem schema.
- README: seção "Como usar com IA", coluna "Por que existe" e a lista de tecnologias do domínio como "dentro do domínio".
- `AGENTS.md`: aponta o guia de operação, a trilha e os ADRs.

Na 0.7 os arquivos passaram para a árvore do córtex, sem a pasta `exemplo/`, e a chave de versão virou `versao_definicoes`.

## Fora desta versão

Gerenciador e equipamento, ordem de regras, cluster, vários equipamentos, nível de impacto, ativação gradual, ingestão parceira e API. Estão no backlog com a fase "Depois".
