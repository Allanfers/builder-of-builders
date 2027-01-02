# azure_app_gateway_adicionar_url

Publica uma nova URL em um Application Gateway que já existe.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/adicionar-url/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/adicionar-url/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_adicionar_url_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_adicionar_url_host` | texto | sim | Nome completo a publicar, como app.exemplo.com.br |
| `azure_app_gateway_adicionar_url_ip_backend` | texto | sim | Endereço IPv4 do servidor de destino |
| `azure_app_gateway_adicionar_url_porta_backend` | numero | sim | Porta do serviço no destino |
| `azure_app_gateway_adicionar_url_certificado` | texto | sim | Certificado já instalado no gateway que cobre o host |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu, e `azure_app_gateway_comum_informado_por`, com quem informou o dado de outro time.

## Altera

- Um listener, uma regra, um backend pool e uma configuração HTTP novos

## Não altera

- Sub-recursos que já existem no gateway

## Desfazer

Ler o estado atual e remover só os itens que esta execução criou. Não reaplicar a cópia inteira, para não apagar mudanças feitas depois.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=adicionar-url -e @entradas.yml
```
