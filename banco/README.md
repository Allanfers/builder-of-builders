# Banco de estado

MySQL 8.4 com o estado, as execuções e os pedidos do portal, com dados fictícios. O container é criado pela [plataforma local](../plataforma/README.md). Nomes e regras estão no [ADR 0016](../cortex/docs/adr/0016-banco-de-estado-em-mysql.md).

```bash
python banco/cortex_banco.py ddl              # gera ddl/*.sql a partir das definições
python banco/cortex_banco.py ddl --conferir   # falha se ddl/ estiver desatualizado
python banco/cortex_banco.py atualizar        # acrescenta as tabelas novas; não altera as que existem
python banco/fim_a_fim.py                     # do contrato ao drift, no gateway simulado
```

- `ddl/`: tabelas e views de cada tecnologia, geradas. Não edite à mão.
- `nucleo.sql`: catálogo e pedidos do portal.
- `registro.py`: recebe por HTTP o registro de cada execução e grava. É por ele que os roles chegam ao banco.
- `coletor.py`: leva o resultado das execuções para o estado, lê os gateways e compara.
- `fim_a_fim.py`: recria e usa só o banco `cortex_ci`. Não toca no `cortex_tst`.

A conexão vem de `CORTEX_BANCO_HOST`, `_PORTA`, `_USUARIO`, `_SENHA` e `_NOME`. Sem senha no ambiente, usa a da plataforma local.

Só o Application Gateway tem coleta. As tabelas das outras tecnologias existem e ficam vazias.
