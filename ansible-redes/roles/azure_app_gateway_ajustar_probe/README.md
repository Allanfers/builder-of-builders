# azure_app_gateway_ajustar_probe

Muda como a saúde de um destino é checada.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/ajustar-probe/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/ajustar-probe/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_ajustar_probe_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_ajustar_probe_probe` | texto | sim | Nome do probe |
| `azure_app_gateway_ajustar_probe_caminho` | texto | não | Novo caminho testado |
| `azure_app_gateway_ajustar_probe_intervalo` | numero | não | Segundos entre checagens, de 1 a 86400 |
| `azure_app_gateway_ajustar_probe_tempo_limite` | numero | não | Segundos até perder a checagem, de 1 a 86400 |
| `azure_app_gateway_ajustar_probe_limite_de_falhas` | numero | não | Falhas seguidas até sair do ar, de 1 a 20 |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- Só os valores informados, no probe pedido

## Não altera

- Os valores não informados
- Outros probes

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=ajustar-probe -e @entradas.yml
```
