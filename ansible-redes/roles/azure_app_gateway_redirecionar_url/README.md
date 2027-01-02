# azure_app_gateway_redirecionar_url

Leva quem acessa um host por HTTP para outro endereço, como o mesmo host em HTTPS.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/redirecionar-url/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/redirecionar-url/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_redirecionar_url_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_redirecionar_url_host` | texto | sim | Host que será redirecionado, como app.exemplo.com.br |
| `azure_app_gateway_redirecionar_url_url_de_destino` | texto | não | Endereço completo de destino. Vazio leva para o mesmo host em HTTPS |
| `azure_app_gateway_redirecionar_url_tipo_de_redirecionamento` | texto | não | Permanent, Found, SeeOther ou Temporary. Vazio usa Permanent |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- Um listener HTTP, uma regra e um redirecionamento novos

## Não altera

- O listener HTTPS do host
- A porta e o IP de entrada, que só são usados

## Desfazer

Ler o estado atual e remover só os itens que esta execução criou. Não reaplicar a cópia inteira, para não apagar mudanças feitas depois.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=redirecionar-url -e @entradas.yml
```
