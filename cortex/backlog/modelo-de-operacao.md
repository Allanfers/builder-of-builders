# Backlog: modelo de operação

### MO-01 Dois repositórios separados

Definido · Prioridade alta · Origem: Conversa

O repositório de definições, novo e chamado de córtex, diz o que cada automação deve fazer: YAML das camadas 0 a 3, skills, agents e validador. O repositório Ansible, que já existe, diz como executa: playbooks, roles e filter plugins. Vale por enquanto.

Verificar: Nenhum playbook ou role no repositório de definições

### MO-02 Ligação entre os repositórios

Em rascunho · Prioridade alta · Origem: Conversa

O contract.yaml de cada capacidade cita o nome do role que a executa.

Verificar: Todo role citado em capacidade habilitada existe no repositório Ansible

### MO-03 Ordem: definição primeiro, código depois

Em rascunho · Prioridade alta · Origem: Sugestão

São dois pull requests: primeiro o do contrato, com aprovação humana, e depois o do role.

Verificar: Pull request do role aponta para um contrato já aprovado

### MO-04 Uma checagem em cada repositório

Em rascunho · Prioridade alta · Origem: Sugestão

O repositório de definições valida os YAML. O repositório Ansible confere se as variáveis do role batem com as entradas do contrato. Complementa o B0-18.

Verificar: Role com variável diferente do contrato tem o merge bloqueado

### MO-05 Habilitar a capacidade só no fim

Em rascunho · Prioridade alta · Origem: Sugestão

A capacidade passa para habilitada quando o role existe e passou nos testes. Complementa o B0-06.

Verificar: Mudança para habilitada sem role testado é recusada

### MO-06 AGENTS.md no repositório Ansible

Em rascunho · Prioridade média · Origem: Sugestão

Context file próprio, para a IA escrever roles no padrão do time. Como o repositório não é clonado, o arquivo não carrega sozinho: a skill precisa lê-lo por MCP antes de gerar código.

Verificar: A skill lê o arquivo por MCP antes de escrever o role

### MO-07 Córtex: ponto de entrada único

Em revisão · Prioridade alta · Origem: Conversa

O dev clona só o córtex e começa os prompts por ele. A IA busca os outros repositórios e sistemas por MCP, quando precisa.

Verificar: Dev cria uma capacidade do contrato ao pull request do role sem clonar outro repositório

### MO-08 Regra de entrada no AGENTS.md do córtex

A detalhar · Prioridade alta · Origem: Conversa

O AGENTS.md diz que o trabalho começa no córtex, que código fica em outro repositório e que o acesso a ele é por MCP. Para saber onde buscar, aponta para o conexoes.yaml.

Verificar: Pedido de role novo resulta em pull request no repositório Ansible, não em código no córtex

### MO-09 Arquivo de definição: conexoes.yaml

Em rascunho · Prioridade alta · Origem: Sugestão

Fica na camada 0. Lista qual repositório guarda o código de cada domínio, quais MCPs existem (GitHub, Ansible, banco de estado) e o que cada um pode fazer. A configuração técnica fica no .mcp.json. Exige schema próprio e não guarda credencial.

Verificar: Validador recusa domínio com automação e sem repositório declarado, e MCP do .mcp.json que não está na lista

### MO-10 Permissões do MCP do GitHub

A detalhar · Prioridade alta · Origem: Sugestão

A IA lê, cria branch e abre pull request, mas não faz merge. Criar branch exige escrita no conteúdo, então o token sozinho não garante isso: proteger a branch principal com aprovação humana obrigatória e não liberar a ferramenta de merge.

Verificar: Tentativa de merge e de escrita direta na branch principal pela IA é recusada

### MO-11 Testes do role no GitHub Actions

Em rascunho · Prioridade alta · Origem: Sugestão

Sem o código na máquina do dev, os testes rodam no Actions do repositório Ansible, em ambiente separado. A IA lê o resultado por MCP e corrige na mesma branch.

Verificar: Pull request do role mostra o resultado dos testes e bloqueia o merge se falhar

### MO-12 MCP do Ansible: escopo

A detalhar · Prioridade média · Origem: Conversa

Definir qual servidor usar e o que a IA pode fazer com ele: só consultar ou também disparar execução. Começar só com consulta.

Verificar: IA consulta uma execução e não consegue disparar outra

### MO-13 Portal e plataforma de execução

Em rascunho · Prioridade média · Origem: Conversa

Uma pessoa pede a capacidade em um portal que lê o contrato, outra aprova no AWX, e o role executa. Hoje existe só em uma máquina, contra o simulador. Cada execução, aplicada ou recusada, fica no banco de estado. Ver os ADRs 0015 e 0016.

Desde o ADR 0017, cada capacidade tem job template e workflow próprios, com GMUD simulada antes da aprovação, e a skill `publicar-capacidade` os cria a partir do GitHub.

Verificar: O pedido só muda o ambiente depois da aprovação, e quem pede pelo portal não consegue aprovar
