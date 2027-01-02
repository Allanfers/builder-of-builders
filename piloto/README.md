# Piloto de mesa

A IA percorreu as quatro camadas do córtex e preencheu tudo, como se o time tivesse respondido cada lacuna. **Os dados são fictícios. Esta branch não deve ir para a `main`.**

## Como preencher os dados reais

Abra [dados-a-preencher.xlsx](dados-a-preencher.xlsx) e comece pela aba **Dados fictícios**. Cada linha traz a pergunta, o que a IA preencheu, onde, o motivo, a referência e a coluna amarela **VALOR REAL**, que é a única a preencher. Escreva `ok` para confirmar.

Depois peça à IA: "distribua as respostas da planilha do piloto".

**O repositório é público.** Torne-o privado antes de enviar ao GitHub a planilha preenchida ou os arquivos já trocados.

### Como a IA distribui

Toda linha preenchida por suposição termina com `INFERIDO` e um código. A troca acha o lugar pelo código, então tanto faz se a linha mudou de número.

```bash
P=ansible-redes/.venv/bin/python
$P piloto/planilha.py importar              # leva as respostas para inferencias.yaml
$P piloto/inferencias.py aplicar            # mostra o que mudaria
$P piloto/inferencias.py aplicar --gravar   # troca e tira a marca
```

1. `importar` lista como "Adaptar antes de aplicar" o que não é troca direta, como um padrão de nome que vira expressão regular. A IA escreve o trecho final em `valor_real`, no `inferencias.yaml`, ou edita o arquivo. Resposta que muda uma decisão, como "não é nossa", é editada à mão.
2. INF-CON-05 e INF-GCP-18 saem das respostas de INF-CON-04 e INF-GCP-16.
3. `aplicar` lista como "Confira à mão" o que ele não troca sozinho.
4. Rode `cortex/ferramentas/validar.py`, `ansible-redes/ferramentas/gerar_role.py --cortex cortex` e `banco/cortex_banco.py ddl`, porque roles e tabelas saem das definições.
5. Rode `planilha.py gerar` se o registro mudar. As respostas já escritas são mantidas.

| Categoria | Quantas | O que fazer |
|---|---|---|
| `dado_ficticio` | 59 | Trocar. Nomes, regiões, tags, donos, identidades |
| `decisao_simulada` | 74 | Decidir. O que está dentro do domínio, que capacidades construir |
| `escolha_tecnica` | 27 | Revisar. Têm fundamento, e o motivo está no registro |

As respostas aos 87 itens do backlog estão em [backlog-respondido.yaml](backlog-respondido.yaml), com o campo `resposta_real` vazio: 11 testadas, 47 com lugar nos arquivos e 29 só como proposta escrita, sem nada construído.

A marca cobre os valores que dependem da empresa. O texto dos contratos, como pré-checagens e rollback, foi escrito pela IA a partir da documentação e não tem marca: precisa de revisão normal.

## O que foi criado

| Domínio | Tecnologia | Capacidades na lista | Com contrato | Com role |
|---|---|---|---|---|
| azure | app-gateway | 25 | 25 | 25 |
| azure | azure-dns | 9 | 2 | 0 |
| azure | vnet | 20 | 2 | 0 |
| cdn | akamai-cdn | 14 | 2 | 0 |
| dns-externo | akamai-dns | 12 | 2 | 0 |
| dns-externo | bind | 10 | 2 | 0 |
| gcp | vpc | 18 | 2 | 0 |

Também: validador, conferidor de fontes, repositório Ansible com simulador da API da Azure e banco de estado em MySQL.

## O que foi testado

| Checagem | Resultado |
|---|---|
| Validador, no modo normal e simulando tudo como `definido` | 0 erros |
| Testes do validador, que estragam uma regra por vez | 35 passaram |
| Campos procurados na especificação do fabricante | 185 encontrados, 0 erros |
| Testes dos filter plugins | 133 passaram |
| `ansible-lint`, perfil `production` | 0 falhas |
| 25 capacidades do Application Gateway no simulador, 4 cenários cada | 100 cenários, 0 falhas |
| Ciclo com banco: contrato, role, coleta, drift, falha e volta | Completo |

## O que não foi testado

- **Nada rodou na Azure, na GCP, na Akamai ou em um BIND.** O simulador foi escrito pela mesma IA que escreveu os roles, então os dois podem repetir o mesmo engano.
- VNet, Azure DNS, GCP, CDN, Akamai DNS e BIND são só definições: não têm role.
- O teste das skills em conversa nova, do `roteiro-de-teste.md`, continua pendente.
- Tempo e retrabalho não foram medidos.

## Melhorias achadas

Já feitas, no [ADR 0014](../cortex/docs/adr/0014-definicoes-0-9-achados-do-piloto.md), que é uma proposta:

- Faltava lugar para a chave de identificação, a integração, o ciclo de mudança e as permissões.
- O Application Gateway tem 25 sub-recursos, e não 24: a conexão de private endpoint tinha ficado fora da conta.
- `sku` citava um objeto inteiro como fonte de um campo de texto.
- `campos-obrigatorios.yaml` usava `lista` para o que é uma escolha entre valores.

Para o time decidir:

- `adicionar-url` não pergunta se o gateway fala HTTP ou HTTPS com o destino. O role assume HTTP.
- `ddos-protection-plan` não está em nenhuma lista do domínio Azure, e a VNet o referencia.
- Entrada numérica não tem mínimo e máximo no contrato; hoje o limite fica no código.
- O módulo `azure_rm_resource` não protege contra duas mudanças ao mesmo tempo no mesmo gateway.
- A regra A11 põe collection de terceiros por último. Para o BIND, ela é a melhor opção, e virou um override de exemplo.
- Não achei collection Ansible oficial da Akamai, mas o Galaxy estava fora do ar. Vale conferir de novo.
