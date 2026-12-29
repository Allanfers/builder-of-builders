# ADR 0009: YAML para o que o validador cobra, markdown para contexto

- Status: aceita
- Camada: 0
- Registrada em: 28/12/2026

## Contexto

Era preciso escolher o formato dos arquivos de definição.

## Decisão

YAML para o que o validador cobra, com schema. Markdown para contexto e motivo, que a IA e as pessoas leem.

## Por quê

O que a máquina impõe precisa de estrutura checável. O que explica intenção precisa de texto livre.

## Consequências

Diagramas ficam em Mermaid dentro do markdown. O GitHub renderiza, mas isso ainda não foi testado neste repositório.
