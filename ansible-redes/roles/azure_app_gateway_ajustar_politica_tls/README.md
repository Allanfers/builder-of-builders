# azure_app_gateway_ajustar_politica_tls

Define as versões e cifras aceitas pelo gateway, por uma política predefinida.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/ajustar-politica-tls/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/ajustar-politica-tls/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_ajustar_politica_tls_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_ajustar_politica_tls_politica` | texto | sim | Nome da política predefinida da Azure. As de 2015 e 2017 aceitam TLS antigo e ficam de fora |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- A política de TLS do gateway

## Não altera

- Listeners e certificados

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=ajustar-politica-tls -e @entradas.yml
```
