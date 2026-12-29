# ADR 0003: Domínio é uma função, cloud é exceção

- Status: aceita
- Camada: 1
- Registrada em: 28/12/2026

## Contexto

Era preciso um critério único para decidir se algo é domínio, tecnologia ou item de outro nível.

## Decisão

Domínio é uma função, como CDN, DNS externo, DNS interno ou load balancer. Cada cloud é exceção: é um domínio, e os serviços dela são tecnologias. Domínios previstos: Azure, AWS, CDN, DNS externo, DNS interno, load balancer, roteamento core, rede de data center, rede de campus, segurança de aplicação e segurança de perímetro.

## Por quê

Um critério por função separa o que muda junto. A exceção da cloud existe porque os serviços dela compartilham conta, identidade e limites.

## Consequências

Segurança de perímetro é o último domínio a ser modelado, porque tem muitos fabricantes e alguns equipamentos são administrados direto neles.
