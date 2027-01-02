# azure_app_gateway_adicionar_servidor

Inclui um servidor em um grupo de destino.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/adicionar-servidor/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/adicionar-servidor/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_adicionar_servidor_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_adicionar_servidor_backend_pool` | texto | sim | Nome do backend pool |
| `azure_app_gateway_adicionar_servidor_endereco` | texto | sim | Endereço IPv4 ou nome do servidor |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu, e `azure_app_gateway_comum_informado_por`, com quem informou o dado de outro time.

## Altera

- A lista de endereços do backend pool

## Não altera

- Os servidores que já estão no grupo

## Desfazer

Ler o estado atual e retirar do grupo só o endereço incluído.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=adicionar-servidor -e @entradas.yml
```
