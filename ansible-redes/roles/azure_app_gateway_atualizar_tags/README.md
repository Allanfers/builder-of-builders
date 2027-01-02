# azure_app_gateway_atualizar_tags

Inclui ou corrige tags do gateway, sem apagar as outras.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/atualizar-tags/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/atualizar-tags/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_atualizar_tags_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_atualizar_tags_tags` | lista | sim | Itens no formato chave=valor |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu, e `azure_app_gateway_comum_informado_por`, com quem informou o dado de outro time.

## Altera

- As tags informadas

## Não altera

- As tags não informadas
- Toda a configuração do gateway

## Desfazer

Devolver o valor anterior das tags alteradas e remover só as que esta execução criou.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=atualizar-tags -e @entradas.yml
```
