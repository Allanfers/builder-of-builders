# Banco local do piloto

PostgreSQL 17 em Docker, só nesta máquina (`127.0.0.1:55432`), sem senha e com dados fictícios. Não use fora do piloto.

```bash
docker compose -f banco/docker-compose.yml up -d
python banco/cortex_banco.py ddl      # gera ddl/*.sql a partir dos technology.yaml
python banco/cortex_banco.py criar    # recria as tabelas e carrega o catálogo. Apaga o que havia
python banco/fim_a_fim.py             # do contrato ao drift, no gateway simulado
docker compose -f banco/docker-compose.yml down      # para; com -v, apaga os dados
```

- `ddl/`: tabelas de cada tecnologia, geradas. Não edite à mão.
- `nucleo.sql`: catálogo, execuções, declarado, desvios e histórico, que valem para todas.

Só o Application Gateway tem coleta. As tabelas das outras tecnologias são criadas e ficam vazias.
