# azure_app_gateway_remover_certificado

Tira do gateway um certificado sem uso. O segredo continua no cofre.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/remover-certificado/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/remover-certificado/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_remover_certificado_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_remover_certificado_certificado` | texto | sim | Nome do certificado no gateway |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- O certificado pedido, no gateway

## Não altera

- O segredo no Key Vault
- Outros certificados

## Desfazer

Ler o estado atual e recriar, a partir da cópia, só os itens que esta execução removeu, com os mesmos nomes e valores. A recriação usa a referência do cofre.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=remover-certificado -e @entradas.yml
```
