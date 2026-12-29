# Núcleo Azure

Versão mínima de cada item para o primeiro teste, em ordem de etapa. A etapa 5 foi adiantada: as skills e o teste da VNet vêm antes do validador, B0-18 (ADR 0013).

| Etapa | ID | Item | Versão mínima | Fica para depois |
|---|---|---|---|---|
| 1 - Definir | B0-12 | Campos obrigatórios | Identificador (Resource ID), origem, visto por último, dono e status de drift | Chave montada, função e demais campos |
| 1 - Definir | B0-32 | Origem do dado | Só dois valores: configurado e aprendido | Atualizado pelo fornecedor |
| 1 - Definir | B0-15 | Estrutura das camadas | Lista de arquivos e campos exigidos em cada camada | Schemas para domínios fora de cloud |
| 1 - Definir | B0-16 | Herança e overrides | Herdar tudo e um arquivo de exceções com motivo | Relatório de exceções repetidas |
| 1 - Definir | B0-05 | Contrato de capacidade | Entradas, saídas, pré-checagem, rollback e conferência final | Nível de impacto, ondas e vários equipamentos |
| 1 - Definir | D1-AZ-01 | Azure: naming | Regra só para Application Gateway e VNet | Demais tipos de recurso |
| 1 - Definir | D1-AZ-02 | Azure: tags | Lista de tags obrigatórias que a empresa já usa | Valores aceitos por tag |
| 1 - Definir | D1-AZ-04 | Azure: identidade | Uma identidade restrita ao resource group de teste | Uma identidade por capacidade |
| 1 - Definir | B0-38 | Fontes oficiais e citação | Campo de fontes no domain.yaml e fonte por campo no technology.yaml | Aviso quando a documentação mudar |
| 1 - Definir | D1-AZ-11 | Azure: fontes oficiais | Microsoft Learn, API REST e azure.azcollection, com acesso testado na rede da empresa | Outras fontes, como exemplos da comunidade |
| 1 - Definir | B0-39 | Lista de tecnologias ao criar um domínio | Lista no domain.yaml com status e limite | Roadmap com datas e responsáveis |
| 1 - Definir | D1-AZ-12 | Azure: lista de tecnologias do domínio | Nomes de todas as tecnologias do domínio; limite só das três primeiras | Limite de todas |
| 1 - Definir | B0-40 | Tecnologia ou sub-recurso | Regra aplicada ao Application Gateway e à lista de tecnologias da Azure | Validar a regra em domínios fora de cloud |
| 1 - Definir | B0-43 | Encontrar sub-recursos na documentação | Roteiro testado em Application Gateway, VNet e Load Balancer | Testar com fabricante fora da Azure |
| 1 - Definir | B0-41 | Mapear capacidades pela documentação | Roteiro de sete passos, testado no Application Gateway | Testar com fabricante de documentação mais fraca |
| 2 - Ler | D1-AZ-07 | Azure: discovery | Coleta do Application Gateway de teste | Demais recursos e frequência definitiva |
| 2 - Ler | D1-AZ-08 | Do recurso para os campos da base | Correspondência para Application Gateway | Demais recursos |
| 2 - Ler | B0-14 | Rastreio e drift | Comparar a última coleta com o que a automação declarou | Histórico completo e correção automática |
| 3 - Cobrar | B0-03 | Policy as code | Três regras: nome, tag e contrato completo | Demais regras |
| 3 - Cobrar | B0-04 | Segredos fora do repositório | Varredura no pull request e certificado só por referência ao cofre | Certificado como objeto comum |
| 3 - Cobrar | B0-18 | Validador | Confere schemas e policies no pull request e bloqueia o merge | Mensagens guiadas para quem está começando |
| 4 - Escrever | T2-AGW-01 | Application Gateway: definição | Escrita à mão, como exemplo | Certificados e probes |
| 4 - Escrever | T2-AGW-02 | Application Gateway: lista de capacidades | Lista completa, com o time confirmando só as primeiras | Confirmar todas e priorizar pelos chamados |
| 4 - Escrever | C3-02 | Adicionar URL | Ler o gateway inteiro, acrescentar a URL e conferir o resto | Remover URL e demais capacidades |
| 4 - Escrever | B0-27 | Controle do input manual | Validar o formato do IP do backend e registrar quem informou | Ingestão do vCenter e API de outro time |
| 4 - Escrever | B0-01 | Idempotência | Rodar duas vezes; a segunda não muda nada | Prova em equipamentos antigos |
| 4 - Escrever | B0-06 | Testes | Execução real em um gateway de teste | Ambiente de teste sob demanda |
| 5 - Provar | T2-S-01 | Skills: criar-tecnologia e criar-capacidade | Consultar as fontes, preencher os arquivos de definição, citar a origem e deixar lacunas visíveis | Skill criar-dominio |
| 5 - Provar | T2-VNET-01 | VNet criada pela IA | A IA gera a tecnologia e uma capacidade; medir o retrabalho | Skill para criar um domínio novo |
