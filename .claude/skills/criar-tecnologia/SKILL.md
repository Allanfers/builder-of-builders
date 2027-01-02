---
name: criar-tecnologia
description: Cria a definição de uma tecnologia nova no córtex (technology.yaml), a partir da documentação oficial, com sub-recursos, dependências, modelo de dados e lista de capacidades. Use quando alguém pedir para criar, modelar ou incluir uma tecnologia em um domínio, como "crie a tecnologia VNet na Azure". Para acrescentar uma ação a uma tecnologia que já existe, use criar-capacidade.
---

# Criar tecnologia

Resultado: um pull request com o `technology.yaml` em `rascunho` e o `domain.yaml` atualizado. Esta skill não escreve código Ansible nem `contract.yaml`.

Os caminhos abaixo partem da raiz do córtex: a pasta que contém `0-base/`. Se ela não for a raiz do repositório, procure em `cortex/`.

## 1. Ler antes de escrever

- `AGENTS.md`: as regras que valem para tudo.
- `0-base/estrutura.yaml`, `0-base/campos-obrigatorios.yaml` e `0-base/schemas/technology.schema.yaml`.
- `1-dominios/<dominio>/domain.yaml`.
- `2-tecnologias/azure/app-gateway/technology.yaml`: exemplo de formato e nível de detalhe. Não copie o conteúdo.

## 2. Conferir se pode criar

| Situação no `domain.yaml` | O que fazer |
|---|---|
| `planejada` | Seguir |
| `a_confirmar` | Perguntar se está dentro do domínio. Só seguir com um "sim" explícito de quem pediu; registrar no pull request quem confirmou |
| `em_construcao` ou `habilitada` | Parar: já existe. Se o pedido é uma ação, usar `criar-capacidade` |
| Em `de_outro_time` | Parar: só pode ser referenciada |
| Fora das duas listas, ou domínio inexistente | Parar e perguntar |

Se o pedido for um sub-recurso, como subnet, explique que ele é modelado dentro da tecnologia pai e pergunte se é ela que a pessoa quer.

## 3. Consultar as fontes oficiais

Use a lista `fontes` do domínio, na ordem. Para um endereço de MCP, use o MCP se estiver configurado; senão, leia a documentação pública do mesmo fornecedor.

- Abra a especificação do recurso de verdade. O que você lembra do treinamento não é fonte.
- Use a versão estável mais recente da API e anote qual foi.
- Se uma fonte não abrir, siga com as outras e registre no pull request. Se nenhuma fonte de modelagem abrir, pare e avise: não há como criar a tecnologia.

## 4. Mapear sub-recursos

Siga `0-base/mapear-sub-recursos.md` até o passo 6. A conta tem de fechar: candidatos = modelados + pendentes.

## 5. Separar as dependências

Liste todo recurso que a especificação referencia, inclusive a partir dos sub-recursos, e classifique:

| O recurso | Então |
|---|---|
| Só existe dentro desta tecnologia | É sub-recurso: passo 4 |
| Existe sozinho e está em `tecnologias` | Campo do tipo `referencia`, com a outra tecnologia citada na `descricao`. Não modele os dados dela aqui |
| Está em `de_outro_time` | Campo do tipo `referencia`. Nunca modelar |
| Existe sozinho e não está em nenhuma lista | Campo do tipo `referencia`, e a lacuna vai para o pull request. Não o inclua no `domain.yaml` sem perguntar |

Pedir "a tecnologia e suas dependências" autoriza criar esta tecnologia, seus sub-recursos e as referências. Cada dependência que existe sozinha é outra tecnologia: no fim, ofereça a lista, com o status de cada uma, para a pessoa escolher as próximas.

## 6. Montar o modelo de dados

- Preencha `identificacao` (como montar a chave única), `integracao` (opção da regra A11, ferramenta e motivo) e `ciclo_de_mudanca`: `efeito_imediato`, `versao_com_ativacao` ou `sincronizacao`. Se a escolha fugir da ordem da A11, registre em `overrides.yaml`, com ADR.
- Se o fornecedor atende mais de um domínio, cite-o em `fornecedor`, e os dados comuns ficam em `1-dominios/fornecedores/`.
- Só entra campo que alguma capacidade usa ou cuja mudança interessa como drift. Não copie a API inteira.
- Cada campo cita `fonte` com o caminho exato na especificação. Sem fonte, `a_definir`.
- `tabela` segue a regra R24: `tb_<domínio>__<tecnologia>` no recurso principal e `tb_<domínio>__<tecnologia>__rec_<nome>` no sub-recurso.
- Não repita os campos de `campos-obrigatorios.yaml` nem modele as `tabelas_herdadas` dele, como drift e histórico. Elas são geradas para cada tecnologia.
- Em `drift.comparar`, só o que a pessoa configura. Valor calculado pela plataforma não entra.
- Em `proibido`, comece pelos riscos que a documentação mostra, como uma gravação que substitui o recurso inteiro. Diga no pull request de onde saiu cada item.
- `dono` e tudo o que é padrão da empresa ficam `a_definir`, salvo se a pessoa informou.

## 7. Mapear as capacidades

Siga `0-base/mapear-capacidades.md`. Além disso:

- **Avalie sempre o ciclo de vida da própria tecnologia:** criar e remover o recurso principal são capacidades dela, como `criar-gateway`. Se uma não couber, registre em `fora_da_lista`, com o motivo.
- Avalie também criar, alterar e remover cada sub-recurso.
- Todas nascem `a_confirmar`. Só vira `planejada` a que a pessoa confirmar de forma explícita.
- Volte ao passo 4: se uma capacidade exige um sub-recurso pendente, use `falta_modelar` e marque o pendente como `modelar`.

## 8. Gravar

1. `2-tecnologias/<dominio>/<tecnologia>/technology.yaml`, com `status: rascunho`. Não crie pastas de capacidade.
2. No `domain.yaml`, mude o status da tecnologia para `em_construcao`. Em domínio cloud, se faltar o tipo de recurso em `plataforma.naming`, inclua com `a_definir`. Não mexa no resto.
3. Se houver item da tecnologia em `backlog/`, atualize o status.

## 9. Conferir

Inclua a tecnologia em `ferramentas/fontes.yaml` e rode `ferramentas/validar.py` e `ferramentas/conferir_fontes.py`, até os dois saírem sem erro. Eles cobrem os dois primeiros itens e o último. Os outros dependem da sua leitura:

- [ ] O YAML abre sem erro e segue o schema: campos exigidos, nenhum campo a mais, valores das listas e formato dos nomes.
- [ ] Regras R01, R02, R05, R06, R08 a R19, R21, R22 e R24 de `estrutura.yaml`, uma a uma.
- [ ] A conta de sub-recursos fecha.
- [ ] Toda operação da API está em uma capacidade ou em `fora_da_lista`.
- [ ] Reabra a especificação e confirme o caminho de cada campo citado. O que não encontrar vira `a_definir`.

## 10. Entregar

Parta da branch principal atualizada, salvo se a pessoa indicar outra. Crie a branch `tecnologia-<nome>`, faça o commit e abra o pull request. Nunca faça merge. Se não der para abrir, entregue o link da branch. Na descrição:

- fontes consultadas, com versão, e as que não abriram;
- total de sub-recursos encontrados, modelados e pendentes;
- tabela de dependências, com a classificação do passo 5;
- capacidades propostas, para o time confirmar;
- tudo o que ficou `a_definir` e quem pode responder;
- quem confirmou o quê durante a conversa.

Na resposta à pessoa, dê o link, as perguntas que só o time responde e as próximas capacidades ou dependências que ela pode pedir.
