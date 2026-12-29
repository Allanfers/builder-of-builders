# Entendimento do projeto

Trilha de leitura do córtex, do porquê ao como, descendo as camadas. Serve para quem está conhecendo o repositório e para quem vai explicá-lo a outra pessoa. Uma IA pode seguir a mesma ordem: cada passo diz o que ler e por quê.

## Trilha

```mermaid
flowchart TD
    subgraph contexto["1. Contexto"]
        P1["README.md<br/>o que é e o que cada camada entrega"]
        P2["AGENTS.md<br/>vocabulário e regras de trabalho"]
        P3["docs/decisoes.md e docs/adr/<br/>decidido, motivos, sugestão e em aberto"]
    end

    subgraph base["2. Camada 0: base do mecanismo"]
        P4["0-base/estrutura.yaml<br/>quais arquivos cada camada tem"]
        P5["0-base/campos-obrigatorios.yaml<br/>campos de toda tabela do banco"]
    end

    subgraph exemplo["3. Exemplo de referência: Azure"]
        P6["1-dominios/azure/domain.yaml<br/>camada 1: o domínio"]
        P7["2-tecnologias/azure/app-gateway/technology.yaml<br/>camada 2: a tecnologia"]
        P8["0-base/mapear-sub-recursos.md<br/>como os sub-recursos foram achados"]
        P9["0-base/mapear-capacidades.md<br/>como as capacidades foram listadas"]
        P10["capacidades/adicionar-url/contract.yaml<br/>camada 3: a capacidade"]
    end

    subgraph fecho["4. Fechamento"]
        P11["0-base/schemas/<br/>formato que o validador cobra"]
        P12["backlog/<br/>o que falta"]
    end

    P1 --> P2 --> P3 --> P4 --> P5 --> P6 --> P7 --> P8 --> P9 --> P10 --> P11 --> P12
```

## Passo a passo

| # | Ler | O que você vai entender | Por que nesta posição |
|---|---|---|---|
| 1 | `README.md` | O propósito do repositório e o que cada camada entrega e por quê | É a visão geral |
| 2 | `AGENTS.md` | O vocabulário: quatro camadas, sub-recurso, fronteira de dados, domínio por função | Os arquivos seguintes usam esses termos sem explicar |
| 3 | `docs/decisoes.md` e `docs/adr/` | O que está decidido e por quê, o que ainda é sugestão e o que está em aberto | Evita explicar como certo algo que ainda é rascunho |
| 4 | `0-base/estrutura.yaml` | Quais arquivos cada camada precisa ter e as regras que cruzam as camadas | É o mapa do repositório |
| 5 | `0-base/campos-obrigatorios.yaml` | Os campos que toda tabela do banco carrega: identificador, origem, visto por último, dono e status de drift | É o esqueleto que toda tecnologia herda |
| 6 | `1-dominios/azure/domain.yaml` | Camada 1: as tecnologias do domínio com status e limite, as fontes oficiais e o que vale para todas | Primeiro arquivo preenchido, o topo da herança |
| 7 | `2-tecnologias/azure/app-gateway/technology.yaml` | Camada 2: modelo de dados, sub-recursos, o que gera drift, lista de capacidades e o que é proibido | Mostra a herança do domínio na prática |
| 8 | `0-base/mapear-sub-recursos.md` | Onde procurar os sub-recursos na documentação: nos tipos filhos e nas listas dentro do recurso | Depois de ver o resultado, o roteiro explica como se chegou nele |
| 9 | `0-base/mapear-capacidades.md` | Como partir da lista de operações da documentação, agrupar pela intenção de quem pede e registrar o que ficou de fora | É o roteiro seguinte, na mesma ordem de criar uma tecnologia |
| 10 | `2-tecnologias/azure/app-gateway/capacidades/adicionar-url/contract.yaml` | Camada 3: o que entra, o que muda, como conferir e como desfazer | Aqui aparece o valor: a ação fica previsível e reversível |
| 11 | `0-base/schemas/` | O formato exato de cada arquivo: domínio, tecnologia, capacidade e overrides | Com um arquivo preenchido na mão, o schema só descreve o que você já viu |
| 12 | `backlog/` | O que falta construir e em que ordem | Fecha com o estado real |

## Regra em dois níveis

- `0-base/estrutura.yaml` diz quais arquivos precisam existir.
- Os schemas dizem o que precisa estar dentro de cada arquivo.

O validador cobra os dois. Ele ainda não existe: está no backlog.

## Para explicar a outra pessoa

Conte na mesma ordem e pare no passo 10, o `contract.yaml`. É onde as pessoas entendem o valor.

O Application Gateway é o melhor exemplo para o passo 8: dos 24 sub-recursos encontrados, só 6 foram modelados e os outros 18 ficaram pendentes, cada um com o motivo.

## Caminhos mais curtos

- **Só quero a ideia geral:** passos 1 a 3.
- **Vou criar uma tecnologia nova:** passos 7, 8 e 9, depois o `contract.yaml` do passo 10 como modelo.
- **Vou mexer na base:** passos 4, 5 e 11.
