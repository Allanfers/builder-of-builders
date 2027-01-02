# ansible-redes

Roles das 26 capacidades do Application Gateway. No projeto real é um repositório separado; aqui é uma pasta, só para o piloto. As outras tecnologias têm contrato e ainda não têm role.

## Como funciona

O playbook recebe a capacidade e chama o role dela. O role da capacidade passa as entradas para `azure_app_gateway_comum`, que faz sempre a mesma sequência: validar, ler o gateway e guardar a cópia, calcular o estado desejado, pré-checar, gravar, conferir e, se algo falhar, desfazer.

**Todo role nasce em dry run:** lê, calcula e mostra em JSON o que mudaria. Para mudar, é preciso passar `azure_app_gateway_comum_dry_run=false` e o número da GMUD, e só o simulador local é aceito.

`common_gmud` abre a GMUD no workflow de todas as capacidades. Por enquanto, só gera um JSON.

Os roles usam só `ansible.builtin` e os filter plugins desta pasta. Nenhuma collection.

O registro da execução vai por HTTP ao serviço da plataforma, que grava no banco de estado, e é aberto antes da mudança. Sem ele, o role não executa. Os testes contra o simulador usam `registro_em: arquivo`, só para dispensar o banco.

O cálculo está em `plugins/filter/azure_app_gateway.py`, em Python puro, com teste.

## Preparar

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt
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
- A parte que fala com a Azure nunca foi testada: o token e as operações demoradas, como a consulta de saúde, que responde em duas etapas.
- A gravação não é condicional. Se alguém mudar o gateway entre a leitura e a gravação, a mudança dessa pessoa se perde.
