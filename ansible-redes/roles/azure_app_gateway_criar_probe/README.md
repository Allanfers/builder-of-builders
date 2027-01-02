# azure_app_gateway_criar_probe

Passa a checar a saúde de um destino de um jeito próprio.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/criar-probe/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/criar-probe/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_criar_probe_gateway` | texto | sim | Nome do gateway, escolhido entre os que estão no banco |
| `azure_app_gateway_criar_probe_configuracao_http` | texto | sim | Nome da configuração HTTP que vai usar a checagem |
| `azure_app_gateway_criar_probe_caminho` | texto | sim | Caminho testado, começando com barra |
| `azure_app_gateway_criar_probe_host_da_checagem` | texto | sim | Host enviado na checagem |
| `azure_app_gateway_criar_probe_intervalo` | numero | não | Segundos entre checagens, de 1 a 86400. Vazio usa 30 |
| `azure_app_gateway_criar_probe_tempo_limite` | numero | não | Segundos até perder a checagem, de 1 a 86400. Vazio usa 30 |
| `azure_app_gateway_criar_probe_limite_de_falhas` | numero | não | Falhas seguidas até sair do ar, de 1 a 20. Vazio usa 3 |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu.

## Altera

- Um probe novo
- O vínculo da configuração HTTP com o probe

## Não altera

- Os outros valores da configuração HTTP
- Outros probes

## Desfazer

Ler o estado atual, desligar o probe da configuração HTTP e remover só o probe criado.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=criar-probe -e @entradas.yml
```
