# azure_app_gateway_trocar_certificado_da_url

Passa a usar outro certificado em uma URL publicada.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/trocar-certificado-da-url/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/trocar-certificado-da-url/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_trocar_certificado_da_url_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_trocar_certificado_da_url_host` | texto | sim | Nome completo já publicado, como app.exemplo.com.br |
| `azure_app_gateway_trocar_certificado_da_url_certificado` | texto | sim | Nome do certificado já instalado no gateway |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- O certificado do listener do host

## Não altera

- O certificado antigo, que continua instalado
- Outros listeners

## Desfazer

Ler o estado atual e devolver só os valores que esta execução alterou. Não reaplicar a cópia inteira.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=trocar-certificado-da-url -e @entradas.yml
```
