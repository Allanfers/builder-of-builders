# azure_app_gateway_instalar_certificado

Deixa um certificado do cofre disponível no gateway.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/instalar-certificado/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/instalar-certificado/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_instalar_certificado_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_instalar_certificado_certificado` | texto | sim | Nome que o certificado terá no gateway |
| `azure_app_gateway_instalar_certificado_referencia_cofre` | texto | sim | Endereço do segredo no Key Vault, sem versão, para a renovação ser automática |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu, e `azure_app_gateway_comum_informado_por`, com quem informou o dado de outro time.

## Altera

- Um certificado novo, só com a referência ao cofre

## Não altera

- Certificados já instalados
- Listeners

## Desfazer

Ler o estado atual e remover só os itens que esta execução criou. Não reaplicar a cópia inteira, para não apagar mudanças feitas depois.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=instalar-certificado -e @entradas.yml
```
