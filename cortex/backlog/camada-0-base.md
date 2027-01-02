# Backlog: camada 0 - Base do mecanismo

### B0-01 Idempotência

Em rascunho · Prioridade alta · Princípio · Fase: Núcleo Azure · Origem: Conversa

Rodar a mesma automação duas vezes leva ao mesmo resultado, sem mudança na segunda.

Verificar: Segunda execução em ambiente de teste sem nenhuma mudança; check mode onde o módulo suportar

### B0-02 Estado desejado declarado

Em rascunho · Prioridade alta · Princípio · Fase: Depois · Origem: Conversa

Toda tecnologia declara o que deveria existir. O discovery compara com o que existe, e a diferença é o drift. O piloto grava o esperado depois de cada execução, na tabela `base_drift_esperado` de cada tecnologia. Ver o ADR 0016.

Verificar: Existe declaração de estado desejado e regra de comparação para cada tecnologia

### B0-03 Policy as code

Em rascunho · Prioridade alta · Princípio · Fase: Núcleo Azure · Origem: Conversa

Regra que não pode ser quebrada vira código executável, não só texto: naming, tags obrigatórias, proibições.

Verificar: Validador executa as policies no pull request e bloqueia o merge se falhar

### B0-04 Segredos fora do repositório

Em rascunho · Prioridade alta · Princípio · Fase: Núcleo Azure · Origem: Conversa

Credenciais e certificados ficam em cofre, como o Key Vault. O código só referencia.

Verificar: Varredura de segredos no pull request

### B0-05 Contrato de capacidade

Em rascunho · Prioridade alta · Princípio · Fase: Núcleo Azure · Origem: Conversa

Toda capacidade nasce com entradas, saídas, pré-checagens e rollback definidos.

Verificar: Contrato presente e válido contra os schemas da base

### B0-06 Testes obrigatórios

Em rascunho · Prioridade média · Princípio · Fase: Núcleo Azure · Origem: Conversa

Toda capacidade tem teste que executa de verdade, não só checagem de sintaxe.

Verificar: Pasta de testes presente e execução aprovada em ambiente de teste

### B0-07 Menor privilégio

Em rascunho · Prioridade média · Princípio · Fase: Depois · Origem: Conversa

Cada automação usa uma identidade só com as permissões de que precisa.

Verificar: Permissões declaradas no contrato e revisadas na aprovação

### B0-08 Ansible: sempre usar roles

Em revisão · Prioridade alta · Padrão Ansible · Fase: Depois · Origem: Hábito do time

A lógica fica em roles. O playbook só orquestra.

Verificar: Validador recusa playbook com lógica fora de role

### B0-09 Ansible: lógica em filter plugins

Em revisão · Prioridade alta · Padrão Ansible · Fase: Depois · Origem: Hábito do time

Transformação de dados vai para filter plugin, em vez de Jinja longo no playbook.

Verificar: Revisão no pull request; definir um limite objetivo para Jinja

### B0-10 Ansible: nome completo dos módulos

Em revisão · Prioridade média · Padrão Ansible · Fase: Depois · Origem: Conversa

Usar sempre o FQCN, como ansible.builtin.copy.

Verificar: Regra do ansible-lint

### B0-11 Ansible: perfil do ansible-lint

Em rascunho · Prioridade média · Padrão Ansible · Fase: Depois · Origem: Conversa

Escolher um perfil único, válido para todos os domínios.

Verificar: ansible-lint no pull request com o perfil escolhido

### B0-12 Dados: campos obrigatórios em toda tabela

Em rascunho · Prioridade alta · Modelagem de dados · Fase: Núcleo Azure · Origem: Conversa

Identificador, origem do dado, última vez visto, dono e status de drift. Desde o ADR 0016, também ambiente, escopo, raiz e data de remoção.

Verificar: Validador compara o schema da tecnologia com os campos obrigatórios da base

### B0-13 Dados: convenção de nomes

Em rascunho · Prioridade alta · Modelagem de dados · Fase: Depois · Origem: Sugestão

Padrão único para nomes de tabelas, colunas, chaves e relacionamentos. Padrão proposto no ADR 0016 e cobrado pela regra R24.

Verificar: Validador confere os nomes no schema

### B0-14 Dados: rastreio de alterações e drift

Em rascunho · Prioridade alta · Modelagem de dados · Fase: Núcleo Azure · Origem: Conversa

Estrutura comum para registrar o que mudou, quando, por quem e qual foi o desvio. O formato vem da base, e cada tecnologia tem as próprias tabelas. Ver o ADR 0016.

Verificar: Toda tecnologia grava no mesmo formato de histórico

### B0-15 Estrutura das camadas (meta-schema)

Em rascunho · Prioridade alta · Governança · Fase: Núcleo Azure · Origem: Conversa

Define quais arquivos e campos cada domínio, tecnologia e capacidade precisa ter.

Verificar: Validador confere a estrutura contra os schemas

### B0-16 Herança e overrides

Em rascunho · Prioridade alta · Governança · Fase: Núcleo Azure · Origem: Conversa

A camada de baixo é herdada por padrão. Quebra de regra é explícita, justificada e registrada.

Verificar: Validador recusa quebra de regra sem override justificado

### B0-17 Registro de decisões (ADR)

Em revisão · Prioridade média · Governança · Fase: Depois · Origem: Conversa

Um arquivo curto por decisão: contexto, o que foi decidido e por quê.

Verificar: Todo override aponta para um ADR

### B0-18 Validador no pull request

Em rascunho · Prioridade alta · Governança · Fase: Núcleo Azure · Origem: Conversa

Código sem IA, no GitHub Actions, que cobra as regras acima.

Verificar: Merge bloqueado quando a validação falha

### B0-19 Relações entre domínios

A detalhar · Prioridade alta · Modelagem de dados · Fase: Depois · Origem: Simulação

Forma única de registrar que um recurso depende de outro, como CDN, DNS e o VIP no F5.

Verificar: Seguir um nome do DNS até o balanceador pelo banco

### B0-20 Regra de chave de identificação

Em rascunho · Prioridade alta · Modelagem de dados · Fase: Depois · Origem: Simulação

Como montar a chave quando a plataforma não dá um ID único, e como não duplicar pares HA. Detalha o B0-12.

Verificar: Duas coletas seguidas não criam registro duplicado

### B0-21 Ciclo de mudança e tipo de rollback

Em rascunho · Prioridade alta · Governança · Fase: Depois · Origem: Simulação

Lista comum de tipos: versão com ativação, efeito imediato, sincronização. Cada tecnologia declara o seu. Complementa o B0-05.

Verificar: Validador recusa tecnologia sem tipo declarado

### B0-22 Como o Ansible fala com cada plataforma

Em rascunho · Prioridade média · Padrão Ansible · Fase: Depois · Origem: Simulação

Só módulos do próprio Ansible e filter plugins do time. Sem collection e sem pacote da internet. Ver o ADR 0017.

Verificar: Escolha registrada na definição da tecnologia, com motivo

### B0-23 Campo função em todo recurso

A detalhar · Prioridade alta · Modelagem de dados · Fase: Depois · Origem: Sugestão

Marca a função, como DNS externo, mesmo quando o recurso está em uma cloud. Permite consultar todo o DNS sem mudar o domínio. Complementa o B0-12.

Verificar: Uma consulta lista todo o DNS externo, de cloud e de fora dela

### B0-24 Fronteira de dados: dono e referência

Em rascunho · Prioridade alta · Fronteira de dados · Fase: Depois · Origem: Conversa

Todo dado tem um dono. O que é da tribo é modelado e automatizado. O que é de outra tribo, como a VM no vCenter, só é referenciado.

Verificar: Toda tabela declara o dono; dado de fora aparece como referência ou cópia identificada

### B0-25 Fronteira de dados: três modos de obter

Em rascunho · Prioridade alta · Fronteira de dados · Fase: Depois · Origem: Conversa

1) Input manual do solicitante. 2) Ingestão parceira, como as tabelas puxadas dos vCenters. 3) API do time que expõe o dado. Uma capacidade pode começar no manual e trocar de modo depois.

Verificar: Trocar o modo de um dado não muda o resto da automação

### B0-26 Fronteira de dados: frescor e fallback

Em rascunho · Prioridade alta · Fronteira de dados · Fase: Depois · Origem: Conversa

Dado de ingestão parceira tem 'visto por último' e idade máxima. Passou do limite, a automação pede o input manual.

Verificar: Teste com dado vencido cai para o input manual

### B0-27 Fronteira de dados: controle do input manual

Em rascunho · Prioridade alta · Fronteira de dados · Fase: Núcleo Azure · Origem: Conversa

Todo input manual passa por validação de formato e registra quem informou e quando. Se houver valor antigo no banco, a automação mostra os dois e pede confirmação.

Verificar: Teste com formato inválido é recusado; teste com valor diferente do banco pede confirmação

### B0-28 Modo de administração e estado do ativo

A detalhar · Prioridade alta · Modelagem de dados · Fase: Depois · Origem: Simulação

Cada ativo declara se é administrado por gerenciador (e qual) ou direto no equipamento. Com gerenciador, guardar dois estados: o configurado nele e o que vale no equipamento; a mudança entra só pelo gerenciador e o rollback cobre os dois. Direto, há um estado só. Detalha o B0-21.

Verificar: O banco mostra uma regra publicada e ainda não instalada; automação direta em ativo gerenciado é recusada

### B0-29 Ordem entre registros

A detalhar · Prioridade alta · Modelagem de dados · Fase: Depois · Origem: Simulação

Campo de posição para tecnologias em que a ordem muda o efeito, como regras de firewall.

Verificar: Mudar uma regra de posição aparece como drift

### B0-30 Ativo lógico e membros físicos

A detalhar · Prioridade alta · Modelagem de dados · Fase: Depois · Origem: Simulação

Cluster ou par HA é um ativo lógico ligado aos seus membros. A mudança mira o lógico. Detalha o B0-20.

Verificar: Failover não cria ativo novo nem drift falso

### B0-31 Capacidade que muda vários equipamentos

A detalhar · Prioridade alta · Governança · Fase: Depois · Origem: Simulação

Regra para falha no meio: desfazer tudo ou parar e avisar, com o resultado de cada equipamento registrado. Detalha o B0-05.

Verificar: Teste com falha no segundo equipamento segue a regra definida

### B0-32 Origem do dado: configurado, aprendido ou do fornecedor

Em rascunho · Prioridade alta · Modelagem de dados · Fase: Núcleo Azure · Origem: Simulação

Todo dado coletado diz de onde veio: configurado por nós, aprendido por protocolo (rota, DHCP) ou atualizado pelo fornecedor (assinatura de WAF). Só o configurado gera drift. Complementa o B0-12.

Verificar: Rota aprendida nova não aparece como drift

### B0-33 Rollback automático por tempo

A detalhar · Prioridade alta · Governança · Fase: Depois · Origem: Simulação

Mudança que pode cortar o acesso da automação volta sozinha se não for confirmada no prazo. Onde a plataforma não oferece, exigir outro caminho de acesso. Detalha o B0-21.

Verificar: Teste que perde o acesso volta à configuração anterior

### B0-34 Ativação gradual

A detalhar · Prioridade alta · Governança · Fase: Depois · Origem: Simulação

Conceito único para staging, modo de observação e ondas de equipamentos, com critério para avançar ou parar. Detalha o B0-21.

Verificar: Capacidade declara as etapas e o critério de avanço

### B0-35 Nível de impacto e janela de mudança

A detalhar · Prioridade alta · Governança · Fase: Depois · Origem: Simulação

Toda capacidade declara o impacto possível. O nível define quem aprova, se exige janela e se pode rodar sozinha.

Verificar: Validador recusa capacidade sem nível declarado

### B0-36 Certificado como objeto comum

A detalhar · Prioridade média · Modelagem de dados · Fase: Depois · Origem: Simulação

Um registro por certificado, com validade, dono e todos os lugares onde está instalado. A chave privada nunca entra no banco. Complementa o B0-04 e o B0-19.

Verificar: Uma consulta mostra onde está um certificado que vai vencer

### B0-37 Tempo até valer e conferência final

Em rascunho · Prioridade média · Governança · Fase: Depois · Origem: Simulação

A capacidade só termina depois de conferir o efeito, com o tempo de espera de cada tecnologia, como o TTL no DNS. Vale também para o rollback. Detalha o B0-05.

Verificar: Automação não informa sucesso antes da conferência

### B0-38 Fontes oficiais e citação

Em rascunho · Prioridade alta · Governança · Fase: Núcleo Azure · Origem: Conversa

Todo domínio lista suas fontes oficiais, em que ordem consultar e para quê. Todo campo modelado cita a fonte e a versão. Exige um campo novo no domain.yaml e no technology.yaml.

Verificar: Validador recusa tecnologia definida com campo sem fonte

### B0-39 Lista de tecnologias ao criar um domínio

Em rascunho · Prioridade alta · Fronteira de dados · Fase: Núcleo Azure · Origem: Conversa

Todo domínio nasce com a lista das tecnologias que estão dentro dele, com status (planejada, em construção, habilitada) e limite, e do que é de outro time. As planejadas formam o roadmap da camada 2.

Verificar: Pedido para tecnologia fora da lista é recusado com aviso

### B0-40 Tecnologia ou sub-recurso

Em revisão · Prioridade alta · Governança · Fase: Núcleo Azure · Origem: Conversa

O que existe sozinho é tecnologia, como a VNet. O que só existe dentro de outra é sub-recurso, como subnet e peering. Todas as capacidades ficam na tecnologia. Exceção exige ADR.

Verificar: Validador recusa sub-recurso na lista de tecnologias do domínio

### B0-41 Mapear capacidades pela documentação

Em rascunho · Prioridade alta · Governança · Fase: Núcleo Azure · Origem: Conversa

Toda tecnologia nasce com um backlog de capacidades tirado da documentação do fabricante, agrupado pela intenção de quem pede e com fonte citada. O que não vira capacidade fica registrado com motivo.

Verificar: Outra pessoa segue o roteiro e chega a uma lista parecida

### B0-42 Priorizar capacidades pelos chamados

A detalhar · Prioridade média · Governança · Fase: Depois · Origem: Conversa

Usar os pedidos reais que o time recebe para decidir a ordem de construção.

Verificar: As primeiras capacidades correspondem aos chamados mais comuns

### B0-43 Encontrar sub-recursos na documentação

Em rascunho · Prioridade alta · Governança · Fase: Núcleo Azure · Origem: Conversa

Roteiro para a IA achar os sub-recursos de uma tecnologia nova em dois lugares: tipos filhos e listas com nome e identificador próprios. O que não for modelado fica pendente, com motivo. Vem antes do B0-41.

Verificar: Candidatos encontrados = modelados + pendentes
