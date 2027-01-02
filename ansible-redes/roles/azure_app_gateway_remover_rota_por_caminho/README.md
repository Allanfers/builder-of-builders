# azure_app_gateway_remover_rota_por_caminho

Desfaz o destino especial de um caminho, que volta ao destino padrão da URL.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/remover-rota-por-caminho/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/remover-rota-por-caminho/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_remover_rota_por_caminho_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_remover_rota_por_caminho_host` | texto | sim | Nome completo já publicado, como app.exemplo.com.br |
| `azure_app_gateway_remover_rota_por_caminho_caminho` | texto | sim | Caminho exatamente como está na rota |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- A rota do caminho
- O backend pool e a configuração HTTP da rota, só quando ninguém mais usa
- A regra e o mapa de caminhos, quando era a última rota: a regra volta a ser básica

## Não altera

- O destino padrão do host
- Outras rotas do mesmo host

## Desfazer

Ler o estado atual e recriar, a partir da cópia, só os itens que esta execução removeu, com os mesmos nomes e valores. Se a regra voltou a ser básica, devolvê-la para o mapa de caminhos.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=remover-rota-por-caminho -e @entradas.yml
```
