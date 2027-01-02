# ADR 0017: Só Ansible, dry run por padrão e GMUD em todo fluxo

- Status: proposta
- Camada: 0 e 3
- Registrada em: 02/01/2027

## Contexto

O piloto usava collections públicas e dois jobs genéricos no AWX para todas as capacidades. O padrão do time é criar tudo com Ansible e filter plugins. Falta também abrir a GMUD antes de cada mudança, e nada pode tocar um ambiente real por enquanto. Terraform ficou fora.

## Decisão

1. Os playbooks usam só módulos de `ansible.builtin` e filter plugins do time. Nenhuma collection, role ou pacote da internet (A11).
2. Todo role de capacidade nasce em dry run e devolve um JSON com o que mudaria. Só o simulador local aceita desligar (A19).
3. Cada capacidade tem um job template e um workflow. As etapas vêm de `0-base/fluxos.yaml`: simular, GMUD, aprovar e executar.
4. A GMUD é aberta pelo role `common_gmud`, compartilhado. Por enquanto ele só gera um JSON. O role da capacidade recusa mudar sem o número (A20).
5. Todo `contract.yaml` cita o fluxo em `execucao.fluxo`, e o validador recusa fluxo sem GMUD (R25). Capacidade nova já nasce com ela.
6. A publicação lê o ramo aceito no GitHub, cria o job template e o workflow e grava o contrato no catálogo. O portal monta o formulário desse catálogo.

## Por quê

- Um job template por capacidade separa permissão e histórico.
- A política de mudança fica em um lugar só: trocar a GMUD simulada pela real muda um role.
- Simular antes da GMUD evita abrir chamado para pedido inválido, e quem aprova já vê o que muda.
- Portal e AWX usam a mesma versão, então o portal não oferece o que o AWX não tem.
- A verificação e o rollback continuam no role. Em outro job, uma falha entre os dois deixaria a mudança sem volta.

## Consequências

- O Ansible não traz módulo de MySQL. O registro das execuções vai por HTTP a um serviço da plataforma, que grava no banco.
- Sem collection, o time cuida da autenticação e das respostas de cada API. A parte da Azure nunca rodou.
- Uma GMUD recusada na aprovação continua aberta. Com um sistema de chamados real, será preciso fechá-la.
- **No AWX, quem pode editar um workflow também pode aprovar.** A publicação usa o `admin`. Separar os dois papéis depende de quem roda a publicação, e não de uma permissão do AWX.
- Passos de execução em Python, fora de filter plugin, ficam para outra decisão.
- Substitui a ordem de integração da A11 e os itens 1 e 2 do ADR 0015 no que toca aos jobs.
