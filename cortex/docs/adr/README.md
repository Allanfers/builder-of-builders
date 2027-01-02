# ADRs

Um arquivo por decisão, numerado na ordem em que foi registrada. A pasta é única e não se separa por camada, porque uma decisão costuma cruzar camadas. A camada vai no topo de cada arquivo.

## Regras

- Nome: `NNNN-titulo-em-minusculas.md`.
- Status: proposta, aceita ou substituída. Decisão substituída não é apagada: o status muda e aponta para a nova.
- Cada ADR tem contexto, decisão, por quê e consequências, em poucas linhas.
- Todo override em `overrides.yaml` cita o número de um ADR que existe. O validador cobra (R21).
- Decisão nova entra aqui. `docs/decisoes.md` fica só com sugestões, pontos em aberto e próximos passos.

## Índice

| ADR | Título | Camada | Status |
|---|---|---|---|
| [0001](0001-quatro-camadas-e-heranca.md) | Quatro camadas e herança com override | todas | aceita |
| [0002](0002-git-para-definicoes-banco-para-estado.md) | Definições no Git, estado no banco, sem ferramenta externa | 0 | aceita |
| [0003](0003-dominio-e-uma-funcao.md) | Domínio é uma função, cloud é exceção | 1 | aceita |
| [0004](0004-dns-externo-e-interno.md) | DNS externo e DNS interno são domínios separados | 1 | aceita |
| [0005](0005-tecnologia-ou-sub-recurso.md) | Tecnologia ou sub-recurso | 1 e 2 | aceita |
| [0006](0006-fronteira-de-dados.md) | Fronteira de dados e input manual | 0 e 3 | aceita |
| [0007](0007-lista-de-tecnologias-do-dominio.md) | Lista de tecnologias e responsabilidade do domínio | 1 | aceita |
| [0008](0008-ordem-de-construcao.md) | Ordem de construção: esqueleto pela documentação, Azure primeiro | todas | aceita |
| [0009](0009-yaml-para-validador-markdown-para-contexto.md) | YAML para o que o validador cobra, markdown para contexto | 0 | aceita |
| [0010](0010-dois-repositorios-e-ponto-de-entrada.md) | Dois repositórios e córtex como ponto de entrada | 0 | aceita |
| [0011](0011-compatibilidade-copilot-e-claude-code.md) | Compatível com GitHub Copilot e Claude Code | 0 | aceita |
| [0012](0012-ansible-roles-e-filter-plugins.md) | Ansible com roles e filter plugins | 3 | aceita |
| [0013](0013-teste-da-fabrica-com-vnet.md) | Teste da fábrica com VNet e validador depois das skills | todas | aceita |
| [0014](0014-definicoes-0-9-achados-do-piloto.md) | Definições 0.9, com o que o piloto mostrou que faltava | todas | proposta |
| [0015](0015-plataforma-local-awx-e-portal.md) | Plataforma local do piloto, com AWX, portal e MySQL | 0 e 3 | proposta |
| [0016](0016-banco-de-estado-em-mysql.md) | Banco de estado em MySQL, com tabelas por tecnologia | 0 e 2 | proposta |
| [0017](0017-so-ansible-dry-run-e-gmud.md) | Só Ansible, dry run por padrão e GMUD em todo fluxo | 0 e 3 | proposta |
