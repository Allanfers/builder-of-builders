# Padrão Ansible

Contexto das regras de `0-base/padrao-ansible.yaml`. O YAML diz o que cobrar; este arquivo diz por quê. Está em rascunho: o schema confere o formato, e as regras em si dependem do lint, dos testes e da revisão.

## Fonte única

As regras ficam aqui, na camada 0. O `AGENTS.md` do repositório Ansible apenas aponta para este arquivo, porque é lá que a IA escreve os roles e precisa conhecer a regra. Se a regra mudar, muda em um lugar só.

## Origem de cada regra

| Origem | Regras | Significado |
|---|---|---|
| Hábito do time | A01, A02, A11 | Já é praticado: sempre roles e filter plugins, sem nada da internet |
| Conversa | A03, A04, A09, A19, A20 | Combinado no projeto, ainda sem cobrança automática |
| Exemplo | A05 a A08, A10, A12 a A18 | Só ilustra o tipo de regra que cabe aqui. Ninguém decidiu. Cada uma precisa ser aceita, ajustada ou removida |

## Por quê

| Regra | Motivo |
|---|---|
| A01 Role | O playbook só orquestra, então a mesma lógica serve a qualquer playbook e é testada em um lugar |
| A02 Filter plugin | Jinja longo é difícil de testar e de revisar. Em Python, a transformação tem teste unitário |
| A03 Nome do role | Liga o contrato ao código por um nome, e a checagem entre repositórios (MO-04) tem o que conferir |
| A04 FQCN | Mostra de onde vem o módulo. Fora de `ansible.builtin`, a regra A11 foi quebrada |
| A09 Perfil do lint | Um perfil só, para todos os domínios, evita discussão de estilo a cada pull request. O `production` é a proposta do piloto |
| A11 Sem pacote de fora | O time cria e entende tudo o que executa, e não depende de versão ou disponibilidade de terceiros. Ver o ADR 0017 |
| A12 a A14 Segredo e TLS | Segredo em repositório ou log vaza para quem tem acesso de leitura. Certificado sem verificação abre caminho para interceptação |
| A15 e A16 Privilégio | Menor privilégio limita o dano de um erro ou de um role malicioso (B0-07) |
| A17 Valores fixos | IP, tenant e assinatura no código quebram ao mudar de ambiente e expõem a estrutura |
| A18 Verificar e desfazer | Mantém o contrato da capacidade honesto: toda mudança se confere e se reverte |
| A19 Dry run | Um engano de variável ou de destino mostra um JSON, em vez de mudar o ambiente |
| A20 GMUD | Quem roda o job direto, fora do fluxo, não consegue pular a GMUD |

## O que falta

- Confirmar o perfil do ansible-lint (A09) e o limite objetivo de Jinja (A02), preenchidos por inferência no piloto.
- Decidir quais regras de exemplo entram de verdade. As de segurança foram escritas só para ilustrar.
- Registrar a decisão de manter as práticas na camada 0 em um ADR, quando aceita.
