---
name: criar-capacidade
description: Cria a definição de uma ou mais capacidades (contract.yaml) em uma tecnologia que já existe no córtex, com entradas, pré-checagens, execução, conferência, rollback e testes. Use quando alguém pedir uma automação ou ação nova, como "crie a capacidade remover-url no Application Gateway" ou "quero automatizar a criação de um gateway". Para modelar um serviço que ainda não tem technology.yaml, use criar-tecnologia.
---

# Criar capacidade

Resultado: um pull request com um `contract.yaml` em `rascunho` por capacidade e o `technology.yaml` atualizado. O role é escrito depois, no repositório Ansible, a partir do contrato.

Os caminhos abaixo partem da raiz do córtex: a pasta que contém `0-base/`. Se ela não for a raiz do repositório, procure em `cortex/`.

## 1. Ler antes de escrever

- `AGENTS.md`: as regras que valem para tudo.
- `0-base/estrutura.yaml` e `0-base/schemas/contract.schema.yaml`.
- `1-dominios/<dominio>/domain.yaml` e o `technology.yaml` inteiro, inclusive `proibido`.
- `2-tecnologias/azure/app-gateway/capacidades/adicionar-url/contract.yaml`: exemplo de formato e nível de detalhe.
- Os outros contratos da mesma tecnologia, para usar os mesmos nomes de entrada.

## 2. Encontrar a capacidade

Sem `technology.yaml`, pare e ofereça `criar-tecnologia`.

Compare o pedido com o campo `intencao` de cada capacidade, não só com o nome: "tirar um site do ar" é `remover-url`. Criar ou remover o recurso principal também é capacidade, como `criar-gateway`.

| Situação no `technology.yaml` | O que fazer |
|---|---|
| `planejada` | Seguir |
| `a_confirmar` | Perguntar se o time quer construir. Só seguir com um "sim" explícito de quem pediu; registrar no pull request quem confirmou |
| `em_construcao` ou `habilitada` | Parar: já existe. Mostrar o contrato |
| Em `fora_da_lista` ou contra um item de `proibido` | Parar e mostrar o motivo |
| Não está na lista | Aplicar o teste de agrupamento de `0-base/mapear-capacidades.md`, propor nome, intenção e fonte, e perguntar antes de incluir |

Se o pedido traz várias capacidades, faça as perguntas de uma vez, siga com as liberadas e faça um commit para cada uma.

## 3. Consultar as fontes oficiais

Use a lista `fontes` do domínio, na ordem, e as `fontes_adicionais` da tecnologia. O que você lembra do treinamento não é fonte. Descubra:

- a operação da API e os campos obrigatórios dela;
- se a gravação é parcial ou substitui o recurso inteiro;
- o que a plataforma recusa, como remover algo em uso;
- como a operação é chamada com o que já vem no Ansible (regra A11), sem collection.

Se nenhuma fonte abrir, pare e avise.

## 4. Completar o modelo antes do contrato

1. Liste os sub-recursos que a operação realmente toca ou exige. Não confie só no que a lista da capacidade já diz: a criação do recurso principal costuma exigir vários.
2. O que faltar em `sub_recursos`, modele agora, com campos, fonte e drift, e tire de `sub_recursos_pendentes`.
3. Remova `falta_modelar` do que foi resolvido, inclusive nas outras capacidades que esperavam o mesmo item, e acrescente o item ao `sub_recursos` delas.

## 5. Escrever o contrato

Grave em `capacidades/<capacidade>/contract.yaml`, com `status: rascunho`.

- **Entradas:** o mínimo que a pessoa precisa informar. O que já está no banco usa `fonte: banco`. O que pertence a outro time usa `fora_da_fronteira`, com `dono_do_dado` e `modo: manual`. Texto digitado por alguém exige `formato`; teste a expressão com um valor válido e um inválido.
- **Naming e tags:** se o padrão estiver `a_definir` no domínio, não invente. Use `a_definir` e aponte a lacuna.
- **Pré-checagens:** o recurso existe, não há outra mudança em andamento e nada que a plataforma recusaria. Em remoção, confira se cada item é usado por mais alguém; o que é compartilhado não sai.
- **Execução:** `role` no formato `<dominio>_<tecnologia>_<capacidade>`, com sublinhado, como `azure_app_gateway_adicionar_url`. Seja exato em `altera` e `nao_altera`. Em `permissoes`, só as que a operação exige, com o nome que a documentação do fabricante usa. Em `fluxo`, use `padrao`: é ele que abre a GMUD antes da execução (`0-base/fluxos.yaml`). Nunca escreva a GMUD como passo do contrato.
- **Conferência final:** o efeito pedido aconteceu e o restante continua igual.
- **Rollback:** depende do tipo.

| Tipo | Como desfazer |
|---|---|
| `criacao` | Remover só o que esta execução criou |
| `alteracao` | Devolver só os valores alterados, sem reaplicar a cópia inteira |
| `remocao` | Recriar a partir do que foi guardado. Diga o que não volta, como um IP dinâmico ou dados apagados |
| `operacao` | Fazer a operação inversa. Se não existir, como em limpar cache, diga que não há volta e exija que a pessoa saiba antes |
| `consulta` | Nada a desfazer. Escreva isso em `rollback` e em `execucao.altera` |

- **Testes:** cenários concretos para cada campo. Nunca em recurso de produção.

## 6. Atualizar o que depende

No `technology.yaml`, a capacidade passa para `em_construcao`, com os mesmos `sub_recursos` do contrato. Se houver item em `backlog/`, atualize o status.

## 7. Conferir

Rode `ferramentas/validar.py` até sair sem erro. Ele cobre os dois primeiros itens. Os outros dependem da sua leitura:

- [ ] O YAML abre sem erro e segue o schema: campos exigidos, nenhum campo a mais, valores das listas e formato dos nomes.
- [ ] Regras R01, R02, R06, R08, R11, R13, R14, R16 a R19, R23 e R25 de `estrutura.yaml`, uma a uma.
- [ ] Nada contraria `proibido`.
- [ ] Toda entrada aparece em alguma etapa, e toda etapa tem a entrada de que precisa.
- [ ] Rodar duas vezes seguidas não muda nada na segunda.
- [ ] Se falhar no meio, o rollback descrito ainda funciona.

## 8. Entregar

Parta da branch principal atualizada, salvo se a pessoa indicar outra. Crie a branch `capacidade-<tecnologia>-<capacidade>`, faça o commit e abra o pull request. Nunca faça merge. Se não der para abrir, entregue o link da branch. Na descrição:

- fontes consultadas, com versão, e as que não abriram;
- o que mudou no modelo da tecnologia e por quê;
- tudo o que ficou `a_definir` e quem pode responder;
- quem confirmou o quê durante a conversa;
- **para quem vai escrever o role:** nome do role, entradas que viram variáveis, operação da API, e a referência a `0-base/padrao-ansible.yaml`.

Não escreva playbook nem role no córtex. Na resposta à pessoa, deixe claro que a automação só executa quando o role existir no repositório Ansible, e ofereça a skill `criar-role`.
