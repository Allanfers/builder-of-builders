# azure_app_gateway_adicionar_rota_por_caminho

Manda um caminho de uma URL publicada para outro destino.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/adicionar-rota-por-caminho/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/adicionar-rota-por-caminho/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_adicionar_rota_por_caminho_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_adicionar_rota_por_caminho_host` | texto | sim | Nome completo já publicado, como app.exemplo.com.br |
| `azure_app_gateway_adicionar_rota_por_caminho_caminho` | texto | sim | Caminho começando com barra, como /api/* |
| `azure_app_gateway_adicionar_rota_por_caminho_enderecos_backend` | lista | sim | Endereços IPv4 ou nomes dos servidores do caminho |
| `azure_app_gateway_adicionar_rota_por_caminho_porta_backend` | numero | sim | Porta do serviço no destino |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu, e `azure_app_gateway_comum_informado_por`, com quem informou o dado de outro time.

## Altera

- Um backend pool e uma configuração HTTP novos
- O mapa de caminhos do host, criado se ainda não existir, com a rota nova
- A regra do host, que passa de básica para por caminho quando é a primeira rota

## Não altera

- O destino padrão do host
- Outras rotas do mesmo host

## Desfazer

Ler o estado atual, remover a rota criada e os itens que ela trouxe. Se era a primeira rota, devolver a regra para básica com o destino padrão.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=adicionar-rota-por-caminho -e @entradas.yml
```
