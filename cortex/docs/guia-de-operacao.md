# Guia de operação

Como trabalhar no córtex: um fluxo por tarefa. É a versão para humanos das skills `criar-tecnologia` e `criar-capacidade`, e serve a quem escreve à mão. Para criar domínio, ainda sem skill, a IA também segue este guia.

O modelo de operação é guiado por IA: quem trabalha aqui pede em linguagem simples e a IA segue estes fluxos. O resumo e os exemplos de pedido estão no [README](../README.md#como-usar-com-ia).

Para entender o repositório antes de operar, leia a trilha em [entendimento do projeto](entendimento%20do%20projeto.md).

## O que existe hoje e o que não existe

| Peça | Situação |
|---|---|
| Arquivos de definição, schemas e regras R01 a R20 | Escritos, em rascunho |
| Validador no pull request | Não existe. Hoje a conferência é por revisão humana |
| Skills `criar-tecnologia` e `criar-capacidade` | Escritas, ainda não testadas. Ficam em `.claude/skills/`, na raiz do repositório Git |
| Skill `criar-role` | Rascunho. Falta preencher `.claude/skills/criar-role/preencher.md`; até lá, só gera código de ensaio, fora do córtex |
| MCPs (GitHub, Ansible, banco de estado) | No backlog. Até existirem, quem trabalha clona o córtex e o repositório Ansible |

Os passos abaixo marcam o que é regra decidida e o que ainda é sugestão (MO-03, MO-04, MO-05), a confirmar.

## Regras que valem em todos os fluxos

- Tudo entra por pull request. Ninguém, nem a IA, faz merge ou escreve direto na branch principal.
- Só o time tira um item de `a_confirmar`. Só uma pessoa muda `rascunho` para `definido`.
- Sem fonte oficial, o campo fica `a_definir`. Não se inventa resposta.
- Nenhuma credencial, chave ou certificado nos arquivos. Só a referência ao cofre.
- Quebra de regra vira `overrides.yaml`, com o ADR que a justifica. Decisão nova vira um ADR em `docs/adr/`.
- Código Ansible não entra no córtex.

## Qual fluxo usar

| Quero | Fluxo |
|---|---|
| Começar um domínio novo, como CDN ou DNS externo | Criar domínio |
| Modelar uma tecnologia que já está na lista de um domínio | Criar tecnologia |
| Acrescentar uma ação a uma tecnologia que já existe | Criar capacidade |
| Algo que não encaixa em nenhum | Pare e abra uma discussão. Pode ser um ADR |

Em dúvida entre tecnologia, sub-recurso e capacidade, use a tabela do README.

## Criar domínio

```mermaid
flowchart LR
  A["Critério: é uma função?"] --> B["domain.yaml em rascunho"]
  B --> C["Listar as tecnologias de dentro"]
  C --> D["Time confirma a lista"]
  D --> E["Pull request"]
```

1. Confirme que é uma função (CDN, DNS externo, load balancer). Cada cloud é a exceção: é um domínio, e os serviços dela são tecnologias.
2. Crie `1-dominios/<dominio>/domain.yaml` em `rascunho`, seguindo `0-base/schemas/domain.schema.yaml`.
3. Liste as fontes oficiais, na ordem de consulta.
4. Liste todas as tecnologias que estão dentro do domínio, mesmo sem automação, como `a_confirmar`. O que é de outro time vai em `de_outro_time`.
5. O time confirma a lista. Quem passa uma tecnologia de `a_confirmar` para `planejada` é o time, nunca a IA.
6. Abra o pull request.

Se um fornecedor já aparece em outro domínio, o contrato e o grupo dele ficam em `1-dominios/fornecedores/<fornecedor>.yaml`.

Arquivos que mudam: `1-dominios/<dominio>/domain.yaml` e, se for o caso, o do fornecedor e `0-base/conexoes.yaml`.
Quem aprova: o time dono do domínio.
O validador confere: schema do domínio, R15 (domínio definido sem `a_confirmar`).

## Criar tecnologia

```mermaid
flowchart LR
  A["Está no domain.yaml?"] --> B["Fontes oficiais"]
  B --> C["Sub-recursos"]
  C --> D["Modelo de dados"]
  D --> E["Capacidades"]
  E --> F["Time confirma"]
  F --> G["Pull request"]
```

1. Confira se a tecnologia está na lista do `domain.yaml` com status `planejada`. Se não estiver, pare e pergunte.
2. Crie `2-tecnologias/<dominio>/<tecnologia>/technology.yaml` em `rascunho`, seguindo `0-base/schemas/technology.schema.yaml`.
3. Cite as fontes oficiais de cada campo.
4. Mapeie os sub-recursos com `0-base/mapear-sub-recursos.md`. O que só existe dentro de outro recurso é sub-recurso, não tecnologia.
5. Monte o modelo de dados: campos próprios, o que gera drift e o que é proibido. Não repita campos de `0-base/campos-obrigatorios.yaml`.
6. Levante as capacidades com `0-base/mapear-capacidades.md`, todas como `a_confirmar`, e registre o que ficou fora em `fora_da_lista`, com o motivo.
7. Anote a integração escolhida e o motivo. Sem collection oficial, a ordem proposta é: API chamada por role, Terraform, collection de terceiros (regra A11 do padrão Ansible, ainda rascunho). Vai em `integracao`. Preencha também `identificacao` e `ciclo_de_mudanca`.
8. O time confirma sub-recursos e capacidades. Só então o status muda.
9. Atualize o status da tecnologia no `domain.yaml` e abra o pull request.

Arquivos que mudam: `technology.yaml` e o `domain.yaml` (status).
Quem aprova: o time dono do domínio.
O validador confere: schema, R01 a R14, R17 a R20, R22 e que a pasta só existe para o que está no `domain.yaml` (R09, R10).

## Criar capacidade

```mermaid
flowchart LR
  A["Está no technology.yaml?"] --> B["contract.yaml"]
  B --> C["PR do contrato"]
  C --> D["Role no repositório Ansible"]
  D --> E["Testes do role"]
  E --> F["Habilitar"]
```

1. Confira se a capacidade está na lista do `technology.yaml`. Se não, inclua-a primeiro, como `a_confirmar`, e peça confirmação do time.
2. Crie `2-tecnologias/<dominio>/<tecnologia>/capacidades/<capacidade>/contract.yaml` em `rascunho`, seguindo `0-base/schemas/contract.schema.yaml`: entradas, saídas, pré-checagens, execução, conferência final, rollback e testes.
3. Cite os sub-recursos usados em `sub_recursos`. Cada um precisa existir no `technology.yaml`.
4. Declare a fronteira de dados: de onde vem cada dado que está fora da fronteira (input manual, ingestão parceira ou API).
5. Informe em `execucao.role` o nome do role que vai executar.
6. Abra o pull request do contrato. **Sugestão (MO-03):** o contrato é aprovado antes do código.
7. No repositório Ansible, escreva o role no padrão de `0-base/padrao-ansible.yaml`, em outro pull request. A skill `criar-role` faz isso a partir do contrato. **Sugestão (MO-04):** esse repositório confere se as variáveis do role batem com as entradas do contrato.
8. Rode os testes do role. **Sugestão (MO-05):** a capacidade só vai para `habilitada` quando o role existe e passou nos testes.

Arquivos que mudam: o `contract.yaml` (e, se for o caso, o `technology.yaml`); no repositório Ansible, o role.
Quem aprova: uma pessoa, em cada pull request.
O validador confere: schema do contrato, R14, R16 a R18 e R23. Que o role existe e tem as entradas do contrato, quem confere é o `gerar_role.py --conferir`, no repositório Ansible.

## Status em uma olhada

| Status | Significa | Tem pasta? |
|---|---|---|
| `a_confirmar` | Veio da documentação, falta o time validar | Não |
| `planejada` | O time quer construir | Não |
| `em_construcao` | Tem arquivo de definição em rascunho | Sim |
| `habilitada` | Tem arquivo de definição `definido` | Sim |

## Ainda em aberto

- Os passos 6 a 8 de criar capacidade dependem de confirmar MO-03, MO-04 e MO-05.
- Mudou um fluxo aqui, mude a skill correspondente, e vice-versa.
- O fluxo de alterar ou remover uma tecnologia ou capacidade existente ainda não foi desenhado.
