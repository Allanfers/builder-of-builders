# ADR 0014: Definições 0.9, com o que o piloto mostrou que faltava

- Status: proposta
- Camada: todas
- Registrada em: 29/12/2026

## Contexto

O piloto percorreu as quatro camadas com o Application Gateway inteiro, VNet, Azure DNS, GCP, CDN Akamai, Akamai DNS e BIND. Os formatos da 0.8 não tinham lugar para algumas respostas que a IA precisou dar.

## Decisão

1. O `technology.yaml` passa a exigir `identificacao` (B0-20), `integracao` (B0-22) e `ciclo_de_mudanca` (B0-21).
2. O `contract.yaml` passa a exigir `execucao.permissoes` (B0-07).
3. Domínio cloud declara `plataforma.regioes_permitidas` (D1-AZ-05).
4. Todo override cita um ADR (B0-17).
5. Fornecedor usado em mais de um domínio fica em `1-dominios/fornecedores/` (D1-M-12).
6. A camada 0 ganha `conexoes.yaml` (MO-09), e todos os arquivos dela têm schema.
7. Três regras novas: R21 (override e ADR), R22 (fornecedor) e R23 (domínio com contrato tem repositório).
8. Etapas iguais entre capacidades de uma tecnologia ficam em um role `<dominio>_<tecnologia>_comum` (A03).
9. No BIND, registros usam `community.general.nsupdate` antes de API por role e Terraform, fora da ordem da regra A11.

## Por quê

- Sem `identificacao`, cada tecnologia fora de cloud montaria a chave de um jeito, e duas coletas duplicariam registros.
- O rollback muda com o ciclo: na Azure se grava de novo, na Akamai se ativa a versão anterior, no BIND se espera os secundários.
- Akamai aparece em CDN e em DNS externo. Contrato e grupo estariam repetidos.
- Com 25 capacidades no mesmo recurso, ler, gravar, conferir e desfazer eram iguais em todas.
- O BIND recebe mudança de registro pelo protocolo da RFC 2136, e o módulo já o fala.

## Consequências

- Arquivo da 0.8 não passa no schema da 0.9: falta preencher os campos novos.
- O item 9 depende de uma pessoa aprovar o override. O nome que está lá é fictício.
- Esta decisão só vale se o time aceitar. Recusar um item pede desfazer o campo no schema.
