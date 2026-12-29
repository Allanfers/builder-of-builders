# ADR 0006: Fronteira de dados e input manual

- Status: aceita
- Camada: 0 e 3
- Registrada em: 28/12/2026

## Contexto

Cada dado tem dono ou é referência de outro sistema, e nem sempre há API.

## Decisão

A regra fica na camada 0 e o modo é escolhido no contrato de cada capacidade. Três modos: input manual, ingestão parceira, API. Dado parceiro vencido cai para input manual. O input manual valida formato, registra quem informou e quando, e pede confirmação se diferir do banco.

## Por quê

Declarar o modo no contrato torna visível de onde vem cada dado e o que acontece quando a fonte falha.

## Consequências

Falta cruzar `campos-obrigatorios.yaml` com as tabelas existentes do banco.
