# Decisões

Registro até 02/01/2027. Cada decisão tem um ADR em [`adr/`](adr/README.md). A tabela abaixo é o índice: o motivo e as consequências estão no ADR. Decisão nova entra primeiro como ADR.

## Decidido

| Tema | Decisão | ADR |
|---|---|---|
| Camadas | 0 Base do mecanismo, 1 Domínio tecnológico, 2 Tecnologia, 3 Capacidade | [0001](adr/0001-quatro-camadas-e-heranca.md) |
| Herança | A camada de baixo herda por padrão. Particularidade é extensão; quebra de regra é override explícito, justificado e registrado | [0001](adr/0001-quatro-camadas-e-heranca.md) |
| Onde fica cada coisa | Definições no Git. Estado do ambiente no banco de dados que já existe, que vira a fonte da verdade do estado | [0002](adr/0002-git-para-definicoes-banco-para-estado.md) |
| Ferramenta externa de source of truth | Não usar, por enquanto | [0002](adr/0002-git-para-definicoes-banco-para-estado.md) |
| Critério de domínio | Domínio é uma função. Cada cloud é exceção: é um domínio, e os serviços dela são tecnologias | [0003](adr/0003-dominio-e-uma-funcao.md) |
| DNS externo e interno | Externo: a internet resolve o nome. Interno: só a rede da empresa resolve | [0004](adr/0004-dns-externo-e-interno.md) |
| Tecnologia ou sub-recurso | O que existe sozinho é tecnologia. O que só existe dentro de outra é sub-recurso. Capacidades ficam na tecnologia | [0005](adr/0005-tecnologia-ou-sub-recurso.md) |
| Fronteira de dados | Regra na camada 0; modo escolhido no contrato de cada capacidade. Três modos: input manual, ingestão parceira, API. Dado parceiro vencido cai para input manual | [0006](adr/0006-fronteira-de-dados.md) |
| Input manual | Valida formato, registra quem informou e quando, e pede confirmação se diferir do banco | [0006](adr/0006-fronteira-de-dados.md) |
| Lista de tecnologias | Todo domínio nasce com a lista das tecnologias que estão dentro dele, mesmo sem automação. Ela é o roadmap da camada 2 | [0007](adr/0007-lista-de-tecnologias-do-dominio.md) |
| Lista do domínio e responsabilidade | A lista do `domain.yaml` diz o que está dentro do domínio. A responsabilidade do time fica no `limite` de cada tecnologia, e o que é de outro time fica em `de_outro_time`. Em `a_confirmar`, a dúvida é se a tecnologia entra na lista | [0007](adr/0007-lista-de-tecnologias-do-dominio.md) |
| Backlog de capacidades | Começa como esqueleto pela documentação do fabricante. Priorizar por chamados fica para depois | [0008](adr/0008-ordem-de-construcao.md) |
| Por onde começar | Núcleo mínimo só para Azure. Segurança de perímetro é o último domínio | [0008](adr/0008-ordem-de-construcao.md) |
| Formato | YAML para o que o validador cobra; markdown para contexto e motivo | [0009](adr/0009-yaml-para-validador-markdown-para-contexto.md) |
| Repositórios | Dois, por enquanto: córtex (definições) e o repositório Ansible, que já existe e fica como está | [0010](adr/0010-dois-repositorios-e-ponto-de-entrada.md) |
| Ponto de entrada | A meta é o dev clonar só o córtex. Os MCPs que permitem isso estão no backlog; até lá, ele clona os dois | [0010](adr/0010-dois-repositorios-e-ponto-de-entrada.md) |
| Ferramentas de IA | Compatível com GitHub Copilot e Claude Code | [0011](adr/0011-compatibilidade-copilot-e-claude-code.md) |
| Hábito do time no Ansible | Sempre roles e filter plugins | [0012](adr/0012-ansible-roles-e-filter-plugins.md) |
| Teste da fábrica | A tecnologia do teste é a VNet, no lugar do Azure DNS. O validador vem depois das skills | [0013](adr/0013-teste-da-fabrica-com-vnet.md) |

Domínios previstos: Azure, AWS, CDN, DNS externo, DNS interno, load balancer, roteamento core, rede de data center, rede de campus, segurança de aplicação, segurança de perímetro.

## Sugestões ainda sem confirmação

- Definições 0.9: campos novos, regras R21 a R23 e override no BIND ([ADR 0014](adr/0014-definicoes-0-9-achados-do-piloto.md), proposta).
- Plataforma local do piloto: AWX no Minikube, portal de capacidades e MySQL ([ADR 0015](adr/0015-plataforma-local-awx-e-portal.md), proposta).
- Banco de estado em MySQL, com tabelas por tecnologia, trava por recurso e regra R24 ([ADR 0016](adr/0016-banco-de-estado-em-mysql.md), proposta).
- Só Ansible e filter plugins, sem collections; dry run por padrão; um job template e um workflow por capacidade, com GMUD antes de executar ([ADR 0017](adr/0017-so-ansible-dry-run-e-gmud.md), proposta).
- Contrato aprovado antes do código do role (MO-03).
- Checagem nos dois repositórios: o Ansible confere se as variáveis do role batem com o contrato (MO-04).
- Capacidade só fica habilitada com o role testado (MO-05).
- `conexoes.yaml` na camada 0, com repositórios e MCPs (MO-09). O arquivo existe, com dados fictícios.

## Em aberto

1. Cruzar `0-base/campos-obrigatorios.yaml` com as tabelas que já existem no banco. Outras pendências dependem desta.
2. Confirmar quais das 18 tecnologias `a_confirmar` da Azure estão dentro do domínio e o limite de cada uma.
3. Confirmar as capacidades do Application Gateway.
4. Preencher naming e tags da Azure com o padrão da empresa.
5. Definir se o dono é squad, tribo ou outro nível.

## Considerado liberado

Agents, skills e MCP no Copilot: Allan informou que sim em 28/12/2026. Falta testar no ambiente.

## Próximos passos de construção

Como testar as skills, passo a passo: [roteiro-de-teste.md](roteiro-de-teste.md).

1. Testar a skill `criar-capacidade` no Application Gateway, começando por `remover-url`.
2. Teste da fábrica: VNet criada pela skill `criar-tecnologia`, medindo tempo, erros achados na revisão e correções manuais.
3. Exigir no GitHub a aprovação do validador, que já roda no pull request (`cortex/ferramentas/`).
