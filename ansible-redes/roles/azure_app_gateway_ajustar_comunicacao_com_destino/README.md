# azure_app_gateway_ajustar_comunicacao_com_destino

Muda porta, tempo limite, afinidade de sessão ou drenagem da comunicação com o destino.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/ajustar-comunicacao-com-destino/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/ajustar-comunicacao-com-destino/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_ajustar_comunicacao_com_destino_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_ajustar_comunicacao_com_destino_configuracao_http` | texto | sim | Nome da configuração HTTP |
| `azure_app_gateway_ajustar_comunicacao_com_destino_porta` | numero | não | Nova porta do serviço no destino |
| `azure_app_gateway_ajustar_comunicacao_com_destino_tempo_limite` | numero | não | Segundos de espera pela resposta, de 1 a 86400 |
| `azure_app_gateway_ajustar_comunicacao_com_destino_afinidade` | booleano | não | Manter a sessão no mesmo servidor |
| `azure_app_gateway_ajustar_comunicacao_com_destino_drenagem_segundos` | numero | não | Segundos de drenagem, de 1 a 3600. Zero desliga |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- Só os valores informados, na configuração HTTP pedida

## Não altera

- Os valores não informados
- Outras configurações HTTP

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=ajustar-comunicacao-com-destino -e @entradas.yml
```
