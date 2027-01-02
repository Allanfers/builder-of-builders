# azure_app_gateway_reescrever_requisicao

Define um cabeçalho na requisição que segue até o servidor.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/reescrever-requisicao/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/reescrever-requisicao/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_reescrever_requisicao_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_reescrever_requisicao_host` | texto | sim | Nome completo já publicado, como app.exemplo.com.br |
| `azure_app_gateway_reescrever_requisicao_cabecalho` | texto | sim | Nome do cabeçalho |
| `azure_app_gateway_reescrever_requisicao_valor` | texto | sim | Valor do cabeçalho. Aceita variáveis do gateway, como {var_host} |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- O conjunto de reescrita do host, criado se ainda não existir
- O vínculo da regra com o conjunto

## Não altera

- Reescritas de outros cabeçalhos
- Conjuntos de reescrita de outras URLs

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira. Se o conjunto foi criado, desligá-lo da regra e removê-lo.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=reescrever-requisicao -e @entradas.yml
```
