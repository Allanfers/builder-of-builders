# Decisões

Registro até 28/12/2026. Os ADRs ainda não têm lugar definido; até lá, as decisões ficam aqui.

## Decidido

| Tema | Decisão |
|---|---|
| Camadas | 0 Base do mecanismo, 1 Domínio tecnológico, 2 Tecnologia, 3 Capacidade |
| Herança | A camada de baixo herda por padrão. Particularidade é extensão; quebra de regra é override explícito, justificado e registrado |
| Onde fica cada coisa | Definições no Git. Estado do ambiente no banco de dados que já existe, que vira a fonte da verdade do estado |
| Ferramenta externa de source of truth | Não usar, por enquanto |
| Critério de domínio | Domínio é uma função. Cada cloud é exceção: é um domínio, e os serviços dela são tecnologias |
| DNS externo e interno | Externo: a internet resolve o nome. Interno: só a rede da empresa resolve |
| Tecnologia ou sub-recurso | O que existe sozinho é tecnologia. O que só existe dentro de outra é sub-recurso. Capacidades ficam na tecnologia |
| Fronteira de dados | Regra na camada 0; modo escolhido no contrato de cada capacidade. Três modos: input manual, ingestão parceira, API. Dado parceiro vencido cai para input manual |
| Input manual | Valida formato, registra quem informou e quando, e pede confirmação se diferir do banco |
| Lista de tecnologias | Todo domínio nasce com a lista do que o time administra, mesmo sem automação. Ela é o roadmap da camada 2 |
| Backlog de capacidades | Começa como esqueleto pela documentação do fabricante. Priorizar por chamados fica para depois |
| Por onde começar | Núcleo mínimo só para Azure. Segurança de perímetro é o último domínio |
| Formato | YAML para o que o validador cobra; markdown para contexto e motivo |
| Repositórios | Dois, por enquanto: córtex (definições) e o repositório Ansible, que já existe e fica como está |
| Ponto de entrada | A meta é o dev clonar só o córtex. Os MCPs que permitem isso estão no backlog; até lá, ele clona os dois |
| Ferramentas de IA | Compatível com GitHub Copilot e Claude Code |
| Hábito do time no Ansible | Sempre roles e filter plugins |

Domínios previstos: Azure, AWS, CDN, DNS externo, DNS interno, load balancer, roteamento core, rede de data center, rede de campus, segurança de aplicação, segurança de perímetro.

## Sugestões ainda sem confirmação

- Contrato aprovado antes do código do role (MO-03).
- Checagem nos dois repositórios: o Ansible confere se as variáveis do role batem com o contrato (MO-04).
- Capacidade só fica habilitada com o role testado (MO-05).
- `conexoes.yaml` na camada 0, com repositórios e MCPs (MO-09).

## Em aberto

1. Cruzar `0-base/campos-obrigatorios.yaml` com as tabelas que já existem no banco. Outras pendências dependem desta.
2. Confirmar quais das 18 tecnologias `a_confirmar` da Azure são do time e o limite de cada uma.
3. Confirmar as capacidades do Application Gateway.
4. Preencher naming e tags da Azure com o padrão da empresa.
5. Definir se o dono é squad, tribo ou outro nível.
6. Lugar dos ADRs.

## Considerado liberado

Agents, skills e MCP no Copilot: Allan informou que sim em 28/12/2026. Falta testar no ambiente.

## Próximos passos de construção

1. Skills `criar-tecnologia` e `criar-capacidade`, em `.claude/skills/`. Primeiro teste: `remover-url` no Application Gateway.
2. Validador no GitHub Actions, com os schemas e as regras R01 a R20 de `0-base/estrutura.yaml`.
3. Teste da fábrica: Azure DNS criado pela IA, medindo tempo, reprovações e correções manuais.
