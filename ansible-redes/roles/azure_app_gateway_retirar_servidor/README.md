# azure_app_gateway_retirar_servidor

Tira um servidor do grupo de destino sem derrubar quem está usando.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/retirar-servidor/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/retirar-servidor/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_retirar_servidor_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_retirar_servidor_backend_pool` | texto | sim | Nome do backend pool |
| `azure_app_gateway_retirar_servidor_endereco` | texto | sim | Endereço do servidor, como está no grupo |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- A lista de endereços do backend pool

## Não altera

- Os outros servidores do grupo
- A configuração HTTP, que só é lida

## Desfazer

Ler o estado atual e devolver ao grupo só o endereço retirado.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=retirar-servidor -e @entradas.yml
```
