# Backlog: camada 3 - Capacidades

### C3-01 Contrato declara os dados de fora

Em rascunho · Prioridade alta · Fronteira de dados · Fase: Depois · Origem: Conversa

Cada capacidade lista os dados que vêm de fora da fronteira e o modo escolhido para cada um. Exemplo: adicionar URL precisa do IP do backend, vindo do vCenter por ingestão parceira. Aplica o B0-25.

Verificar: Validador recusa dado externo sem dono e modo declarados

### C3-02 Application Gateway: adicionar URL

Em rascunho · Prioridade alta · Capacidade de referência · Fase: Núcleo Azure · Origem: Conversa

Primeira capacidade, escrita à mão. Lê o gateway inteiro, acrescenta só a URL pedida e confere que o resto não mudou.

Verificar: Em gateway de teste: URL responde, demais regras iguais, rollback funciona
