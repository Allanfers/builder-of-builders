# Backlog: camada 1 - Domínio tecnológico

### D1-AZ-01 Azure: naming dos recursos

Em rascunho · Prioridade alta · Naming e tags · Fase: Núcleo Azure · Origem: Conversa

Padrão de nome por tipo de recurso, com exceções para os que têm limite próprio de tamanho ou caracteres.

Verificar: Policy confere o nome no pull request

### D1-AZ-02 Azure: tags obrigatórias

Em rascunho · Prioridade alta · Naming e tags · Fase: Núcleo Azure · Origem: Conversa

Lista de tags que todo recurso precisa ter e os valores aceitos.

Verificar: Policy confere tags no pull request; discovery aponta recursos sem tag

### D1-AZ-03 Azure: hierarquia

Em rascunho · Prioridade alta · Hierarquia · Fase: Depois · Origem: Conversa

Management group, subscription e resource group: onde cada tecnologia pode morar.

Verificar: Validador recusa tecnologia sem escopo permitido declarado

### D1-AZ-04 Azure: identidade e acesso

Em rascunho · Prioridade alta · Identidade e acesso · Fase: Núcleo Azure · Origem: Conversa

Service principal ou managed identity usada pela automação, com o RBAC mínimo. Detalha o B0-07.

Verificar: Papel e escopo declarados e revisados na aprovação

### D1-AZ-05 Azure: regiões permitidas

Em rascunho · Prioridade média · Regiões e rede · Fase: Depois · Origem: Conversa

Lista de regiões em que se pode criar recursos.

Verificar: Policy recusa região fora da lista

### D1-AZ-06 Azure: rede base

A detalhar · Prioridade média · Regiões e rede · Fase: Depois · Origem: Conversa

Topologia adotada, como hub e spoke, e o que as tecnologias podem assumir dela.

Verificar: Documento aprovado e referenciado pelas tecnologias que dependem de rede

### D1-AZ-07 Azure: fonte do discovery

A detalhar · Prioridade alta · Discovery · Fase: Núcleo Azure · Origem: Conversa

De onde vem o estado, como o Resource Graph, com que frequência e o que ele não cobre.

Verificar: Comparar uma amostra do banco com o ambiente real

### D1-AZ-08 Azure: do recurso para os campos da base

Em rascunho · Prioridade alta · Discovery · Fase: Núcleo Azure · Origem: Conversa

Como o ID do recurso Azure e seus dados preenchem os campos obrigatórios. Depende do B0-12.

Verificar: Todo registro da Azure preenche os campos obrigatórios da base

### D1-AZ-09 Azure: versão da collection

Em rascunho · Prioridade média · Ferramental · Fase: Depois · Origem: Conversa

Versão fixada da azure.azcollection e regra para atualizar.

Verificar: Versão fixada no arquivo de dependências e conferida no pull request

### D1-AZ-10 Azure: relação com o Azure Policy

A detalhar · Prioridade média · Ferramental · Fase: Depois · Origem: Conversa

O que é cobrado pelo Azure Policy, o que é cobrado pelo validador e como evitar regra duplicada. Complementa o B0-03.

Verificar: Cada regra tem um único responsável registrado

### D1-AZ-11 Azure: fontes oficiais

Em rascunho · Prioridade alta · Fontes oficiais · Fase: Núcleo Azure · Origem: Conversa

1) Microsoft Learn, pelo servidor MCP oficial. 2) Especificações da API REST da Azure, no GitHub, para a modelagem. 3) Documentação da azure.azcollection, para saber o que a automação consegue alterar. Aplica o B0-38.

Verificar: Copilot consulta as três fontes a partir da rede da empresa

### D1-AZ-12 Azure: lista de tecnologias do domínio

Em rascunho · Prioridade alta · Fronteira de dados · Fase: Núcleo Azure · Origem: Conversa

Listar todas as tecnologias que estão dentro do domínio Azure, mesmo sem automação, com o limite de cada uma, e o que é de outro time. Aplica o B0-39.

Verificar: Time confirma que a lista está completa; cada item tem status e limite

### D1-M-01 Critério do que é um domínio

Em rascunho · Prioridade alta · Arquivos de domínio · Fase: Depois · Origem: Conversa

Domínio é uma função, como CDN, DNS externo, DNS interno ou load balancer. O fornecedor entra como tecnologia. Exceção: cada cloud é um domínio, e os serviços dela, inclusive DNS, são tecnologias.

Verificar: Todo item do inventário cai em um único domínio, sem dúvida

### D1-M-02 Decisão: registrar o critério em ADR

Em rascunho · Prioridade alta · Arquivos de domínio · Fase: Depois · Origem: Conversa

CDN, DNS externo e DNS interno são domínios separados. DNS externo: a internet resolve o nome. DNS interno: só a rede da empresa resolve. O mesmo nome nos dois lados são duas zonas, uma em cada domínio. Akamai é tecnologia dentro de CDN e, se usada, de DNS externo. DNS de cloud fica na cloud.

Verificar: ADR aprovado

### D1-M-03 Arquivo: perguntas.md

A detalhar · Prioridade alta · Arquivos de domínio · Fase: Depois · Origem: Conversa

Roteiro da entrevista com quem cria o domínio. Rascunho na aba Simulação domínios.

Verificar: Alguém de fora do projeto responde sem ajuda

### D1-M-04 Arquivo: domain.yaml

Em rascunho · Prioridade alta · Arquivos de domínio · Fase: Depois · Origem: Conversa

O que vale para todos os fornecedores do domínio: função, dono, vocabulário, campos comuns e dependências. Identidade, hierarquia e ferramenta ficam na tecnologia, exceto em cloud, onde ficam no domínio.

Verificar: Validador confere campos; 'não se aplica' só com motivo

### D1-M-05 Arquivo: spec.md

A detalhar · Prioridade média · Arquivos de domínio · Fase: Depois · Origem: Conversa

Intenção do domínio, limites, responsável e o que fica fora.

Verificar: Seções obrigatórias preenchidas

### D1-M-06 Arquivo: discovery.yaml

A detalhar · Prioridade alta · Arquivos de domínio · Fase: Depois · Origem: Simulação

Campos comuns que toda coleta do domínio entrega. A fonte e a chave de cada fornecedor ficam na tecnologia, exceto em cloud.

Verificar: Uma coleta de amostra preenche todos os campos obrigatórios

### D1-M-07 Pasta: policies

A detalhar · Prioridade média · Arquivos de domínio · Fase: Depois · Origem: Conversa

Regras executáveis do domínio, com um exemplo que passa e um que falha para cada regra.

Verificar: Exemplos executados no pull request

### D1-M-08 Arquivo: context file por domínio

A detalhar · Prioridade média · Arquivos de domínio · Fase: Depois · Origem: Conversa

Texto curto em .github/instructions que aponta para o domain.yaml, sem repetir as regras.

Verificar: Regras do domínio aparecem no contexto ao editar um arquivo dele

### D1-M-09 Skill: criar-dominio

A detalhar · Prioridade alta · Arquivos de domínio · Fase: Depois · Origem: Conversa

Faz a entrevista, preenche os arquivos de definição, aponta lacunas e abre o pull request. Não inventa resposta.

Verificar: Pergunta sem resposta fica marcada como pendente

### D1-M-10 Exemplo de referência: Azure

Em rascunho · Prioridade alta · Arquivos de domínio · Fase: Depois · Origem: Conversa

Domínio Azure preenchido nos arquivos de definição, para servir de modelo.

Verificar: Passa no validador sem exceção não justificada

### D1-M-11 Teste das definições: load balancer, com F5 BIG-IP

A detalhar · Prioridade média · Arquivos de domínio · Fase: Depois · Origem: Conversa

Repetir a simulação com um dev que não conhece o padrão e com os dados reais do ambiente.

Verificar: Medir tempo, dúvidas e correções manuais

### D1-M-12 Dados de fornecedor em mais de um domínio

Em rascunho · Prioridade média · Arquivos de domínio · Fase: Depois · Origem: Simulação

Quando o mesmo fornecedor aparece em dois domínios, como Akamai em CDN e DNS externo, credencial, contrato e grupo ficam em um arquivo só, referenciado pelos dois.

Verificar: Nenhum dado do fornecedor repetido em dois domínios
