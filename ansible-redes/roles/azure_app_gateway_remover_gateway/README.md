# azure_app_gateway_remover_gateway

Elimina um Application Gateway que não publica mais nenhum endereço.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/remover-gateway/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/remover-gateway/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_remover_gateway_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_remover_gateway_confirmacao` | texto | sim | O nome do gateway, digitado de novo por quem pede |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- O gateway, com todos os seus sub-recursos

## Não altera

- A subnet, o IP público, a política de WAF e o cofre

## Desfazer

Recriar o gateway a partir da cópia, com o mesmo nome. Um IP privado dinâmico pode voltar diferente, e o tráfego fica parado até a criação terminar.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=remover-gateway -e @entradas.yml
```
