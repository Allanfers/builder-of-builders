# azure_app_gateway_consultar_saude_dos_destinos

Mostra se os servidores de destino estão respondendo.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/consultar-saude-dos-destinos/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/consultar-saude-dos-destinos/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_consultar_saude_dos_destinos_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_consultar_saude_dos_destinos_backend_pool` | texto | não | Limita a consulta a um grupo. Vazio consulta todos |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- Nada. É só leitura

## Não altera

- Todo o gateway

## Desfazer

Nada a desfazer: a capacidade não altera o gateway.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=consultar-saude-dos-destinos -e @entradas.yml
```
