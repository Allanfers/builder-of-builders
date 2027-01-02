# ansible-redes

Roles das 25 capacidades do Application Gateway. No projeto real é um repositório separado; aqui é uma pasta, só para o piloto. As outras tecnologias têm contrato e ainda não têm role.

## Como funciona

O playbook recebe a capacidade e chama o role dela. O role da capacidade passa as entradas para `azure_app_gateway_comum`, que faz sempre a mesma sequência: validar, ler o gateway e guardar a cópia, calcular o estado desejado, pré-checar, gravar, conferir e, se algo falhar, desfazer.

O registro da execução vai para o banco de estado, aberto antes da mudança. Sem o banco, o role não executa. Os testes contra o simulador usam `registro_em: arquivo`, só para dispensar o banco.

O cálculo está em `plugins/filter/azure_app_gateway.py`, em Python puro, com teste.

## Preparar

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt
ansible-galaxy collection install -r requirements.yml -p .collections
```

## Testar, sem Azure

```bash
python -m pytest -q tests/unit
ansible-lint
python tests/e2e/rodar.py remover-url          # uma capacidade, contra o simulador
python tests/e2e/rodar.py --parte 1/2 --processos 3   # metade; rode 2/2 em outro terminal
```

O simulador (`tests/simulador/arm.py`) imita as regras do Application Gateway que o piloto precisou. Ele não substitui um gateway de teste.

## Limites conhecidos

- Nenhum role rodou contra a Azure.
- O módulo `azure_rm_resource` não envia `If-Match`. Se alguém mudar o gateway entre a leitura e a gravação, a mudança dessa pessoa se perde.
