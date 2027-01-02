---
name: criar-role
description: RASCUNHO. Escreve o role Ansible que executa uma capacidade do córtex, a partir do contract.yaml dela, com tarefas, filter plugins, rollback e testes. Use quando alguém pedir o código, o role ou o playbook de uma capacidade que já tem contrato, como "crie o role da remover-url". Para criar o contrato, use criar-capacidade.
---

# Criar role

> **Rascunho.** O que não veio de `0-base/padrao-ansible.yaml` é boa prática genérica de mercado, ainda não aceita pelo time. Onde o repositório Ansible do time fizer diferente, vale o que ele faz.
>
> **Nesta branch**, `preencher.md` tem valores fictícios, marcados com `INFERIDO`. Trate campo marcado como vazio, a menos que a pessoa peça para seguir com o piloto.

Resultado: um role que executa exatamente o que o `contract.yaml` diz, em um pull request no repositório Ansible. **Nunca grave role, playbook ou filter plugin no córtex.**

Os caminhos `0-base/` e `2-tecnologias/` partem da raiz do córtex, que pode estar em `cortex/`.

## 1. Escolher o modo

Leia `preencher.md`, nesta mesma pasta.

| Situação | Modo |
|---|---|
| Todos os campos obrigatórios preenchidos | **Entrega:** escreve no repositório Ansible e abre pull request |
| Algum obrigatório ainda com `<<PREENCHER_` | **Ensaio:** avise quais faltam e escreva em `../ensaio-ansible/`, ao lado do repositório Git do córtex. Sem commit nem pull request |

Nunca adivinhe o valor de um campo vazio. Em ensaio, use os caminhos `roles/`, `playbooks/` e `plugins/filter/`.

## 2. Ler antes de escrever

1. O `contract.yaml` da capacidade. Sem ele, pare e ofereça `criar-capacidade`.
2. O `technology.yaml`, em especial `proibido`, e o `domain.yaml`.
3. `0-base/padrao-ansible.yaml`: todas as regras. As de origem `exemplo` ainda não foram aceitas; siga-as e avise.
4. No modo entrega: o `AGENTS.md` do repositório Ansible, se existir, e o role de referência, para copiar estrutura e estilo.
5. A documentação do módulo na versão fixada. O que você lembra do treinamento não é fonte.

Confira o contrato:

- **Entrega:** ele precisa estar na branch principal do córtex (MO-03, ainda sugestão). Se não estiver, pergunte antes de seguir.
- **`a_definir` que muda o código**, como naming: em entrega, pare e pergunte. Em ensaio, crie uma variável obrigatória sem valor padrão e liste a lacuna.
- **Contrato incompleto ou errado:** não corrija no código. Aponte o problema e proponha a mudança no contrato, que é a fonte.

## 3. Escolher como integrar

Siga a regra A11: só módulos de `ansible.builtin` e filter plugins do time. **Nenhuma collection, role ou pacote da internet**, nem para teste rápido. Para API, use `ansible.builtin.uri`. Confirme na operação escolhida:

- Ele cobre tudo o que está em `execucao.altera`?
- Ele acrescenta itens ou **substitui a lista inteira**? Se substitui, leia o estado atual, junte a mudança em um filter plugin e grave o conjunto completo. Um erro aqui apaga configuração de outros.
- Como a API responde a uma operação demorada, e como saber que terminou?

Se nada servir, pare e apresente as opções da A11 com prós e contras.

## 4. Escrever o role

O nome é o de `execucao.role`, sem mudar nada.

Se a tecnologia já tem um role `<dominio>_<tecnologia>_comum`, o role da capacidade só chama o comum e passa as entradas, e a lógica nova entra no filter plugin. Se é a segunda capacidade do mesmo recurso, crie o comum.

```
<role>/
  README.md               o que faz, variáveis, exemplo e link do contrato
  defaults/main.yml       só valores opcionais e seguros
  meta/main.yml           versão mínima do Ansible e dependências
  meta/argument_specs.yml uma opção por entrada do contrato
  tasks/main.yml          só a sequência abaixo
  tasks/validar.yml
  tasks/coletar.yml
  tasks/pre_checagens.yml
  tasks/aplicar.yml
  tasks/conferir.yml
  tasks/rollback.yml
```

| Etapa | Vem do contrato | Como |
|---|---|---|
| Validar | `entradas` | Tipo e obrigatoriedade no `argument_specs.yml`; `formato` com `ansible.builtin.assert` |
| Coletar | `rollback.guardar_antes` | Lê o estado atual e guarda a cópia. Leitura roda também em `check_mode` |
| Pré-checar | `pre_checagens` | Um `assert` por item, com mensagem que diga o que a pessoa deve fazer |
| Aplicar | `execucao.altera` | Só o que está na lista. Registra o que foi criado ou alterado de fato |
| Conferir | `conferencia_final` | Lê de novo, com `retries` e `delay`, e compara com a cópia para provar `nao_altera` |
| Desfazer | `rollback.como` | Usa só o registro da etapa Aplicar. Depois executa `rollback.conferir` |

Regras de construção:

- **Dry run por padrão (A19):** o role comum tem `<role>_dry_run: true`. Em dry run ele lê, calcula e mostra um JSON com `dry_run`, `capacidade`, `recurso`, `entradas`, `mudancas`, `motivo` e `avisos`, na tarefa "Mostrar a mudança", que o portal lê. Desligado, só o simulador local é aceito.
- **GMUD (A20):** quem abre é o workflow, com o role `common_gmud`. Não abra GMUD no role da capacidade. Ele só recebe o número em `common_gmud_registro.gmud` e recusa mudar sem ele.
- **Registro:** pelo serviço da plataforma, como em `azure_app_gateway_comum/tasks/registrar_servico.yml`.

- **`block` e `rescue`** em volta de Aplicar e Conferir. O `rescue` desfaz, confere e termina com `ansible.builtin.fail`: uma execução desfeita nunca aparece como sucesso.
- **Pedido já atendido:** se o estado atual já é exatamente o pedido, termine com sucesso e sem mudança. Se existe algo com o mesmo nome e conteúdo diferente, falhe.
- **Se a coleta falhar, não aplique nada.**
- **Entrada `fonte: banco`:** chega como variável. Confira no ambiente real antes de usar.
- **Entrada `fora_da_fronteira`:** o playbook recebe também quem informou e quando, para o registro.
- **Transformação de dados** vai para filter plugin, com teste unitário de caso normal, lista vazia e item repetido.
- **Aprovação humana** acontece antes da execução, na plataforma. Não use `pause` no role.

O playbook só chama o role e passa as variáveis. Escreva-o se ainda não houver um que sirva.

## 5. Testar sem tocar em ambiente real

Rode o que estiver instalado e mostre a saída. O que não der para rodar, declare como não testado.

1. `ansible-playbook --syntax-check`
2. `ansible-lint`, com o perfil de `preencher.md`
3. Testes unitários dos filter plugins

Escreva também os cenários de `testes` do contrato (caminho feliz, idempotência, entrada inválida e rollback), prontos para uma pessoa executar no ambiente de teste.

**Nunca execute o playbook contra a Azure ou qualquer ambiente, nem com `--check`,** sem que a pessoa peça isso de forma explícita e indique o alvo.

## 6. Conferir

- [ ] Cada entrada do contrato tem uma variável, e não há variável obrigatória que o contrato não preveja, salvo as lacunas listadas.
- [ ] Cada item de `pre_checagens`, `altera`, `conferencia_final` e `rollback` tem uma tarefa.
- [ ] Nada em `proibido` ou `nao_altera` é tocado.
- [ ] Regras A01 a A20, uma a uma.
- [ ] Nenhum segredo, IP, tenant ou ID de assinatura no código. `no_log` onde há segredo.
- [ ] Se Aplicar falhar na metade, o rollback desfaz só essa metade.

## 7. Entregar

**Entrega:** no repositório Ansible, crie a branch `role-<nome do role>` a partir da branch principal, faça o commit e abra o pull request. Nunca faça merge. Na descrição: link do contrato, tabela de item do contrato para tarefa, módulo e versão, o que foi testado com o resultado, o que não foi, e as lacunas.

**Ensaio:** diga a pasta onde está o código, os campos que faltam em `preencher.md` e as mesmas informações acima.

Depois do merge, publique com a skill `publicar-capacidade`.

Não mude o status da capacidade para `habilitada`. Isso é de uma pessoa, depois do role testado no ambiente (MO-05, ainda sugestão).
