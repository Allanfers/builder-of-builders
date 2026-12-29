# ADR 0001: Quatro camadas e herança com override

- Status: aceita
- Camada: todas
- Registrada em: 28/12/2026

## Contexto

O mecanismo precisa de níveis com nomes fixos para a IA e o validador saberem onde cada arquivo de definição mora e o que herda de quem.

## Decisão

Quatro camadas: 0 Base do mecanismo, 1 Domínio tecnológico, 2 Tecnologia, 3 Capacidade. A camada de baixo herda por padrão. Particularidade é extensão. Quebra de regra é override explícito em `overrides.yaml`, justificado e com ADR.

## Por quê

Herança por padrão evita repetir regra em cada tecnologia. Override obrigatório com ADR deixa toda exceção rastreável.

## Consequências

Todo override passa a citar o número de um ADR existente. Hoje o `overrides.schema.yaml` não tem esse campo e o validador não existe (backlog B0-17).
