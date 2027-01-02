# azure_app_gateway_associar_politica_de_waf

Protege o gateway ou um endereço com uma política de WAF que já existe.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/associar-politica-de-waf/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/associar-politica-de-waf/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_associar_politica_de_waf_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_associar_politica_de_waf_politica_waf` | texto | sim | Resource ID da política de WAF |
| `azure_app_gateway_associar_politica_de_waf_host` | texto | não | Host a proteger. Vazio protege o gateway inteiro |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu, e `azure_app_gateway_comum_informado_por`, com quem informou o dado de outro time.

## Altera

- A política de WAF do gateway ou do listener do host

## Não altera

- O conteúdo da política, que é de outro time
- A política de outros listeners

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=associar-politica-de-waf -e @entradas.yml
```
