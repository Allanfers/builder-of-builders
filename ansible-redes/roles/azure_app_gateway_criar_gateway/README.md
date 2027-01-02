# azure_app_gateway_criar_gateway

Cria um Application Gateway v2 pronto para receber URLs, com um listener inicial que não publica nenhum endereço.

Gerado a partir de [`cortex/2-tecnologias/azure/app-gateway/capacidades/criar-gateway/contract.yaml`](../../../cortex/2-tecnologias/azure/app-gateway/capacidades/criar-gateway/contract.yaml), que é a fonte. Para mudar entradas ou formatos, mude o contrato e rode `ferramentas/gerar_role.py`. A lógica está em `plugins/filter/azure_app_gateway.py` e as etapas, em `roles/azure_app_gateway_comum`.

## Variáveis

| Variável | Tipo | Obrigatória | O que é |
|---|---|---|---|
| `azure_app_gateway_criar_gateway_nome` | texto | sim | Nome do gateway, no padrão do domínio |
| `azure_app_gateway_criar_gateway_grupo_de_recursos` | texto | sim | Resource group que já existe |
| `azure_app_gateway_criar_gateway_regiao` | texto | sim | Região da Azure |
| `azure_app_gateway_criar_gateway_subnet` | texto | sim | Resource ID da subnet dedicada ao gateway, da tecnologia vnet |
| `azure_app_gateway_criar_gateway_ip_publico` | texto | sim | Resource ID do IP público, da tecnologia ip-publico |
| `azure_app_gateway_criar_gateway_sku` | texto | sim | Standard_v2 ou WAF_v2 |
| `azure_app_gateway_criar_gateway_minimo` | numero | sim | Capacidade mínima, de 0 a 125 |
| `azure_app_gateway_criar_gateway_maximo` | numero | sim | Capacidade máxima, de 2 a 125 |
| `azure_app_gateway_criar_gateway_tags` | lista | sim | Itens no formato chave=valor, com as tags obrigatórias |

Vale também para todas: `azure_app_gateway_comum_solicitante`, com quem pediu, e `azure_app_gateway_comum_informado_por`, com quem informou o dado de outro time.

## Altera

- Um gateway novo, com IP de entrada, portas 80 e 443, listener inicial, regra, backend pool vazio e configuração HTTP

## Não altera

- A VNet, a subnet e o IP público, que só são referenciados
- Outros gateways

## Desfazer

Remover só o gateway que esta execução criou, depois de confirmar que ninguém publicou nada nele.

## Exemplo

Em dry run, que é o padrão: mostra em JSON o que mudaria e não altera nada.

```bash
ansible-playbook playbooks/azure_app_gateway.yml -e capacidade=criar-gateway -e @entradas.yml
```
