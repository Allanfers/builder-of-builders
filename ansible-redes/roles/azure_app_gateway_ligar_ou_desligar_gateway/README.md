# azure_app_gateway_ligar_ou_desligar_gateway

Para ou retoma um gateway. Parado, ele não atende nenhum endereço.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/ligar-ou-desligar-gateway/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/ligar-ou-desligar-gateway/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_ligar_ou_desligar_gateway_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_ligar_ou_desligar_gateway_acao` | texto | sim | ligar ou desligar |
| `azure_app_gateway_ligar_ou_desligar_gateway_confirmacao` | texto | sim | O nome do gateway, digitado de novo por quem pede |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- O estado operacional do gateway

## Não altera

- Toda a configuração do gateway

## Desfazer

Fazer a operação inversa.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=ligar-ou-desligar-gateway -e @entradas.yml
```
