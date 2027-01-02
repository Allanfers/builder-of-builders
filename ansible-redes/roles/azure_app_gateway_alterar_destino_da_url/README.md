# azure_app_gateway_alterar_destino_da_url

Manda uma URL já publicada para outros servidores.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/alterar-destino-da-url/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/alterar-destino-da-url/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_alterar_destino_da_url_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_alterar_destino_da_url_host` | texto | sim | Nome completo já publicado, como app.exemplo.com.br |
| `azure_app_gateway_alterar_destino_da_url_enderecos_backend` | lista | sim | Endereços IPv4 ou nomes dos novos servidores |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu, e `azure_app_gateway_comum_informado_por`, com quem informou o dado de outro time.

## Altera

- Os endereços do backend pool da URL, quando só ela o usa
- Um backend pool novo e o destino da regra, quando o pool atual é compartilhado

## Não altera

- O backend pool que outras URLs usam
- Listener e configuração HTTP

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira. Se um pool foi criado, apontar a regra de volta e removê-lo.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=alterar-destino-da-url -e @entradas.yml
```
