# ADR 0013: Teste da fábrica com VNet e validador depois das skills

- Status: aceita
- Camada: todas
- Registrada em: 29/12/2026

## Contexto

O teste da fábrica previa a IA criar o Azure DNS sozinha, com o validador já pronto. O Azure DNS estava reservado para isso.

## Decisão

1. A tecnologia do teste passa a ser a VNet, com suas dependências. O Azure DNS deixa de ser reservado e continua `planejada`.
2. As skills `criar-tecnologia` e `criar-capacidade` vêm primeiro. O validador fica para depois.
3. São dois testes: criar capacidades novas no Application Gateway e criar a tecnologia VNet.
4. "Dependências" segue o ADR 0005. Subnet e peering são sub-recursos e são modelados na VNet. O que existe sozinho, como NSG e route table, é referenciado e só vira tecnologia em um pedido próprio, depois de confirmado no domínio.

## Por quê

Pedido de Allan em 29/12/2026. O item 4 é a leitura do pedido à luz do ADR 0005.

## Consequências

- Sem validador, a conferência é a da própria skill mais a revisão humana. O teste mede tempo, erros achados na revisão e correções manuais.
- `0-base/mapear-sub-recursos.md` já cita subnet e peering como exemplo. Acertar esses dois não prova que a IA sabe achar sub-recursos; o teste vale pelo modelo de dados, pelas referências e pelas capacidades.
