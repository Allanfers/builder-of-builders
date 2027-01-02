# ansible-redes

Código Ansible das capacidades definidas no córtex. Escreva em português do Brasil.

- O que cada role deve fazer está no `contract.yaml` da capacidade, em `../cortex/2-tecnologias/`. Se o contrato estiver errado, corrija o contrato, não o código.
- As regras de código estão em `../cortex/0-base/padrao-ansible.yaml`. Não as repita aqui.
- Para criar um role, use a skill `criar-role`.
- Todo o conteúdo dos roles de capacidade é gerado por `ferramentas/gerar_role.py`. Mudou o contrato, gere de novo.
- Só `ansible.builtin` e filter plugins daqui. Nunca acrescente collection, role ou pacote da internet: `tests/unit/test_padrao.py` recusa.
- Todo role nasce em dry run, e nada muda sem GMUD.
- A lógica fica em `plugins/filter/`, e as etapas comuns, em `roles/azure_app_gateway_comum`.
- Nunca execute contra a Azure sem que uma pessoa peça e indique o alvo. Os testes usam o simulador.

Toda linha com `INFERIDO INF-...` tem valor fictício do piloto. A lista está em `../piloto/inferencias.yaml`.
