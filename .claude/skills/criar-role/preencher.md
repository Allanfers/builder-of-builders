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
| Endereço do repositório Ansible | `https://github.com/exemplo-org/ansible-redes` <!-- INFERIDO INF-ANS-01 --> | `https://github.com/minha-org/ansible-redes` |
| Pasta do clone na máquina | `ansible-redes/` <!-- INFERIDO INF-ANS-02 --> | `~/workspace/ansible-redes` |
| Branch principal | `main` <!-- INFERIDO INF-ANS-03 --> | `main` |
| Pasta dos roles | `roles/` <!-- INFERIDO INF-ANS-04 --> | `roles/` |
| Pasta dos playbooks | `playbooks/` <!-- INFERIDO INF-ANS-05 --> | `playbooks/` |
| Pasta dos filter plugins | `plugins/filter/` <!-- INFERIDO INF-ANS-06 --> | `plugins/filter/`, ou dentro de cada role |
| Role de referência do time | `roles/azure_app_gateway_comum` <!-- INFERIDO INF-ANS-17 --> | `roles/azure_nsg_criar_regra` |
| Versão do ansible-core | `2.21.7` <!-- INFERIDO INF-ANS-08 --> | a que o time usa em produção |
| Collection e versão | `azure.azcollection 4.4.0` <!-- INFERIDO INF-DOM-05 --> | `azure.azcollection`, na versão fixada pelo time |

## Decisões do time

Enquanto vazias, a skill usa o valor provisório e avisa no resultado.

| Campo | Valor | Provisório |
|---|---|---|
| Perfil do ansible-lint (A09) | `production` <!-- INFERIDO INF-ANS-09 --> | `production` |
| Limite de Jinja no role (A02) | `Até dois filtros por expressão, sem laço nem condição aninhada` <!-- INFERIDO INF-ANS-18 --> | Até dois filtros por expressão, sem laço nem condição aninhada |
| Nome das variáveis do role | `<role>_<entrada do contrato>` <!-- INFERIDO INF-ANS-19 --> | `<role>_<entrada do contrato>` |
| Ferramenta de teste do role | `pytest para filtros e simulador local para os roles` <!-- INFERIDO INF-ANS-20 --> | `pytest` para filtros; sem teste de role automatizado |

## Necessários para ler o banco e executar

Enquanto vazios, a skill escreve o código com variável obrigatória e não testa essa parte.

| Campo | Valor | Exemplo |
|---|---|---|
| Como o role recebe os dados do banco | `Variáveis entregues pela plataforma de execução` <!-- INFERIDO INF-ANS-21 --> | API interna, ou variáveis já entregues pela plataforma |
| Cofre de segredos | `kv-cortex-tst` <!-- INFERIDO INF-ANS-22 --> | nome do Key Vault, sem o segredo |
| Identidade da automação | `id-cortex-automacao-tst` <!-- INFERIDO INF-DOM-06 --> | managed identity da automação |
| Onde as automações executam | `AWX` <!-- INFERIDO INF-ANS-23 --> | AWX, Ansible Automation Platform ou pipeline |
| Ambiente de teste | `rg-cortex-piloto-tst` <!-- INFERIDO INF-ANS-16 --> | resource group exclusivo de teste |
| Onde guardar a cópia anterior à mudança | `Pasta .registro/ na execução, carregada depois na tabela execucoes` <!-- INFERIDO INF-ANS-07 --> | storage da automação, com retenção definida |
