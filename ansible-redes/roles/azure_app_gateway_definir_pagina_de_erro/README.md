# azure_app_gateway_definir_pagina_de_erro

Mostra uma página de erro própria em uma URL publicada.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/definir-pagina-de-erro/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/definir-pagina-de-erro/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_definir_pagina_de_erro_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_definir_pagina_de_erro_host` | texto | sim | Nome completo já publicado, como app.exemplo.com.br |
| `azure_app_gateway_definir_pagina_de_erro_codigo_http` | numero | sim | Código do erro: 400, 403, 404, 405, 408, 500, 502, 503 ou 504 |
| `azure_app_gateway_definir_pagina_de_erro_url_da_pagina` | texto | sim | Endereço público da página de erro, terminado em .htm ou .html |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- A página de erro do código pedido, no listener do host

## Não altera

- Páginas de erro de outros códigos e de outros hosts

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=definir-pagina-de-erro -e @entradas.yml
```
