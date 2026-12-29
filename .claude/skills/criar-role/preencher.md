# Dados do ambiente Ansible

Troque cada `<<PREENCHER_...>>` pelo valor real. Para ver o que falta:

```bash
grep -n '<<PREENCHER_' .claude/skills/criar-role/preencher.md
```

Nunca grave senha, token ou chave aqui: só o nome ou o endereço de onde o segredo está.

Quando o `conexoes.yaml` existir (MO-09), estes dados passam para lá.

## Obrigatórios para abrir pull request

| Campo | Valor | Exemplo |
|---|---|---|
| Endereço do repositório Ansible | `<<PREENCHER_REPO_URL>>` | `https://github.com/minha-org/ansible-redes` |
| Pasta do clone na máquina | `<<PREENCHER_REPO_PASTA_LOCAL>>` | `~/workspace/ansible-redes` |
| Branch principal | `<<PREENCHER_BRANCH_PRINCIPAL>>` | `main` |
| Pasta dos roles | `<<PREENCHER_PASTA_ROLES>>` | `roles/` |
| Pasta dos playbooks | `<<PREENCHER_PASTA_PLAYBOOKS>>` | `playbooks/` |
| Pasta dos filter plugins | `<<PREENCHER_PASTA_FILTROS>>` | `plugins/filter/`, ou dentro de cada role |
| Role de referência do time | `<<PREENCHER_ROLE_EXEMPLO>>` | `roles/azure_nsg_criar_regra` |
| Versão do ansible-core | `<<PREENCHER_VERSAO_ANSIBLE>>` | a que o time usa em produção |
| Collection e versão | `<<PREENCHER_COLLECTION_VERSAO>>` | `azure.azcollection`, na versão fixada pelo time |

## Decisões do time

Enquanto vazias, a skill usa o valor provisório e avisa no resultado.

| Campo | Valor | Provisório |
|---|---|---|
| Perfil do ansible-lint (A09) | `<<PREENCHER_PERFIL_LINT>>` | `production` |
| Limite de Jinja no role (A02) | `<<PREENCHER_LIMITE_JINJA>>` | Até dois filtros por expressão, sem laço nem condição aninhada |
| Nome das variáveis do role | `<<PREENCHER_PADRAO_VARIAVEIS>>` | `<role>_<entrada do contrato>` |
| Ferramenta de teste do role | `<<PREENCHER_FERRAMENTA_TESTE>>` | `pytest` para filtros; sem teste de role automatizado |

## Necessários para ler o banco e executar

Enquanto vazios, a skill escreve o código com variável obrigatória e não testa essa parte.

| Campo | Valor | Exemplo |
|---|---|---|
| Como o role recebe os dados do banco | `<<PREENCHER_ACESSO_BANCO>>` | API interna, ou variáveis já entregues pela plataforma |
| Cofre de segredos | `<<PREENCHER_COFRE>>` | nome do Key Vault, sem o segredo |
| Identidade da automação | `<<PREENCHER_IDENTIDADE>>` | managed identity da automação |
| Onde as automações executam | `<<PREENCHER_PLATAFORMA_EXECUCAO>>` | AWX, Ansible Automation Platform ou pipeline |
| Ambiente de teste | `<<PREENCHER_AMBIENTE_TESTE>>` | resource group exclusivo de teste |
| Onde guardar a cópia anterior à mudança | `<<PREENCHER_LOCAL_BACKUP>>` | storage da automação, com retenção definida |
