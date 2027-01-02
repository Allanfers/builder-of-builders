# azure_app_gateway_ajustar_escala

Muda a capacidade mínima e máxima do gateway.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/ajustar-escala/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/ajustar-escala/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_ajustar_escala_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_ajustar_escala_minimo` | numero | sim | Capacidade mínima, de 0 a 125 |
| `azure_app_gateway_ajustar_escala_maximo` | numero | sim | Capacidade máxima, de 2 a 125 |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- A capacidade mínima e máxima do gateway

## Não altera

- O modelo contratado (SKU)
- Todos os sub-recursos

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=ajustar-escala -e @entradas.yml
```
