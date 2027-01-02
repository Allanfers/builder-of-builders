# azure_app_gateway_ligar_ou_desligar_http2

Liga ou desliga o HTTP/2 entre os clientes e o gateway.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/ligar-ou-desligar-http2/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/ligar-ou-desligar-http2/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_ligar_ou_desligar_http2_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_ligar_ou_desligar_http2_acao` | texto | sim | ligar ou desligar |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- O suporte a HTTP/2 do gateway, que vale para todos os listeners

## Não altera

- Todos os sub-recursos
- Escala, SKU, política de TLS e tags

## Desfazer

Ler o estado atual e devolver só o valor do HTTP/2. Não reaplicar a cópia inteira.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=ligar-ou-desligar-http2 -e @entradas.yml
```
