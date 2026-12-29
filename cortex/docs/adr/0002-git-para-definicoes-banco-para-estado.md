# ADR 0002: Definições no Git, estado no banco, sem ferramenta externa

- Status: aceita
- Camada: 0
- Registrada em: 28/12/2026

## Contexto

Era preciso decidir onde ficam as definições e onde fica o estado do ambiente, e se uma ferramenta de source of truth entraria.

## Decisão

Definições ficam no Git. O estado do ambiente fica no banco de dados que já existe, que passa a ser a fonte da verdade do estado. Nenhuma ferramenta externa de source of truth, por enquanto.

## Por quê

Git dá revisão, histórico e pull request para o que muda por decisão humana. O banco já existe e guarda o que muda por observação do ambiente.

## Consequências

Segredos nunca entram no repositório nem no banco. A decisão sobre ferramenta externa pode ser reaberta com novo ADR.
