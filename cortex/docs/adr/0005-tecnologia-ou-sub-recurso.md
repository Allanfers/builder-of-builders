# ADR 0005: Tecnologia ou sub-recurso

- Status: aceita
- Camada: 1 e 2
- Registrada em: 28/12/2026

## Contexto

Recursos filhos, como subnet e peering, podiam virar tecnologias próprias e inflar o domínio.

## Decisão

O que existe sozinho é tecnologia, como a VNet. O que só existe dentro de outra é sub-recurso, com tabela própria ligada ao pai, sem pasta nem capacidades próprias. Todas as capacidades ficam na tecnologia. Juntar ou separar de outro jeito exige ADR.

## Por quê

Uma pasta por tecnologia mantém as capacidades onde o desenvolvedor procura. Sub-recurso com tabela própria mantém o modelo de dados fiel à cloud.

## Consequências

O Application Gateway tem 25 sub-recursos encontrados, 12 modelados e 13 pendentes, cada um com motivo.
