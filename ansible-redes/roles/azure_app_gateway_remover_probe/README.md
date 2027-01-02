# azure_app_gateway_remover_probe

Remove uma checagem própria; quem a usava volta à checagem padrão.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/remover-probe/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/remover-probe/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_remover_probe_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_remover_probe_probe` | texto | sim | Nome do probe |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- O probe
- O vínculo das configurações HTTP que usavam o probe

## Não altera

- Os outros valores das configurações HTTP
- Outros probes

## Desfazer

Ler o estado atual e recriar, a partir da cópia, só os itens que esta execução removeu, com os mesmos nomes e valores. Depois, religar as configurações HTTP que o usavam.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=remover-probe -e @entradas.yml
```
