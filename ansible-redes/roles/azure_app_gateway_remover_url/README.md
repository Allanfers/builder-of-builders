# azure_app_gateway_remover_url

Tira do ar uma URL publicada em um Application Gateway, sem tocar no que ela compartilha com outras.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/remover-url/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/remover-url/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_remover_url_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_remover_url_host` | texto | sim | Nome completo já publicado, como app.exemplo.com.br |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- O listener e a regra do host
- O backend pool e a configuração HTTP do host, só quando ninguém mais usa

## Não altera

- Itens usados por outra URL
- Certificado, probe, porta e IP de entrada

## Desfazer

Ler o estado atual e recriar, a partir da cópia, só os itens que esta execução removeu, com os mesmos nomes e valores.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=remover-url -e @entradas.yml
```
