# ADR 0007: Lista de tecnologias e responsabilidade do domínio

- Status: aceita
- Camada: 1
- Registrada em: 28/12/2026

## Contexto

A lista do `domain.yaml` misturava o que está dentro do domínio com o que o time automatiza.

## Decisão

Todo domínio nasce com a lista das tecnologias que estão dentro dele, mesmo sem automação. Ela é o roadmap da camada 2. A lista diz o que está dentro do domínio. A responsabilidade do time fica no `limite` de cada tecnologia, e o que é de outro time fica em `de_outro_time`. Em `a_confirmar`, a dúvida é se a tecnologia entra na lista.

## Por quê

Separar pertencimento de responsabilidade evita que uma tecnologia saia da lista só porque outro time cuida dela.

## Consequências

Na Azure, 18 das 21 tecnologias estão `a_confirmar`.
