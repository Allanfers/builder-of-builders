# ADR 0004: DNS externo e DNS interno são domínios separados

- Status: aceita
- Camada: 1
- Registrada em: 28/12/2026

## Contexto

CDN e DNS misturavam fornecedores, e o mesmo nome pode existir dentro e fora da empresa.

## Decisão

DNS externo: a internet resolve o nome. DNS interno: só a rede da empresa resolve. O mesmo nome nos dois lados são duas zonas, uma em cada domínio. Akamai é tecnologia dentro de CDN e, se usada, de DNS externo. O DNS de cada cloud fica na cloud.

## Por quê

O critério é quem resolve o nome, não qual produto resolve.

## Consequências

O critério foi testado só em simulação. Falta o teste da fábrica com Azure DNS.
