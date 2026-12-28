# Backlog: camada 2 - Tecnologias

### T2-AGW-01 Application Gateway: definição da tecnologia

Em rascunho · Prioridade alta · Tecnologia de referência · Fase: Núcleo Azure · Origem: Conversa

Modelo de dados, limites e regras próprias, escritos à mão como exemplo de referência.

Verificar: Passa no validador sem override

### T2-AGW-02 Application Gateway: lista de capacidades

Em rascunho · Prioridade alta · Tecnologia de referência · Fase: Núcleo Azure · Origem: Conversa

Esqueleto com 25 capacidades tiradas da documentação da Microsoft. O time confirma, junta ou descarta. Aplica o B0-41.

Verificar: Todo sub-recurso e toda operação da API estão cobertos ou descartados com motivo

### T2-AGW-03 Application Gateway: sub-recursos que faltam

A detalhar · Prioridade baixa · Tecnologia de referência · Fase: Depois · Origem: Simulação

A especificação tem 24 sub-recursos: 6 modelados e 18 pendentes. Modelar os 5 já exigidos (mapa de caminhos, redirecionamento, conjunto de reescrita, porta de entrada e IP de entrada) e decidir os outros 13.

Verificar: Nenhuma capacidade planejada com falta_modelar

### T2-S-01 Skills: criar-tecnologia e criar-capacidade

A detalhar · Prioridade alta · Skills · Fase: Núcleo Azure · Origem: Conversa

Passo a passo para a IA preencher os arquivos de definição. Primeiro passo obrigatório: consultar as fontes oficiais do domínio e citar de onde saiu cada campo. Sem fonte, o campo fica a_definir.

Verificar: Pedido de campo que não existe na documentação resulta em a_definir, não em invenção

### T2-DNS-01 Teste da fábrica: Azure DNS criado pela IA

A detalhar · Prioridade alta · Teste da fábrica · Fase: Núcleo Azure · Origem: Conversa

Pedir ao Copilot a segunda tecnologia a partir do exemplo do Application Gateway.

Verificar: Medir tempo, reprovações do validador e correções manuais
