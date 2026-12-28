# builder-of-builders
# Córtex

Repositório de definições da fábrica de automações (rascunho 0.7). Diz o que cada automação deve fazer; o código Ansible fica em outro repositório.

Quem usa IA começa pelo `AGENTS.md`, que o Copilot e o Claude Code carregam. O `CLAUDE.md` só aponta para ele. Decisões em `docs/decisoes.md`, pendências em `backlog/`.

## O que cada camada entrega

| Camada | Arquivo | Responde a |
|---|---|---|
| 0 - Base do mecanismo | `0-base/estrutura.yaml` | Que arquivos existem e que regras cruzam as camadas |
| 0 - Base do mecanismo | `0-base/campos-obrigatorios.yaml` | Que campos toda tabela do banco tem |
| 0 - Base do mecanismo | `0-base/mapear-sub-recursos.md` | Como encontrar na documentação os sub-recursos de uma tecnologia |
| 0 - Base do mecanismo | `0-base/mapear-capacidades.md` | Como descobrir as capacidades de uma tecnologia |
| 1 - Domínio tecnológico | `domain.yaml` | Quais tecnologias são do time, quais fontes consultar e o que vale para todas |
| 2 - Tecnologia | `technology.yaml` | Que dados guardamos, o que gera drift, que capacidades existem ou virão e o que é proibido |
| 3 - Capacidade | `contract.yaml` | O que entra, o que muda, como conferir e como desfazer |
| 1 a 3, só se precisar | `overrides.yaml` | Que regra foi quebrada, por quê e quem aprovou |

Os formatos estão em `0-base/schemas/`. O exemplo preenchido é Azure, Application Gateway e "adicionar URL".

## Lista de tecnologias do domínio

Ao criar um domínio, o primeiro passo é listar tudo o que o time já administra, mesmo sem automação.

- `a_confirmar`: falta saber se é do time. Não pode ser modelada ainda.
- `planejada`: é do time, mas ainda não tem definição. Forma o roadmap da camada 2.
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

## O que mudou na 0.7

Os arquivos passaram para a árvore do córtex, sem a pasta `exemplo/`, e a chave de versão virou `versao_definicoes`. Entraram `AGENTS.md`, `CLAUDE.md`, `docs/` e `backlog/`.

## Fora desta versão

Gerenciador e equipamento, ordem de regras, cluster, vários equipamentos, nível de impacto, ativação gradual, ingestão parceira e API. Estão no backlog com a fase "Depois".
