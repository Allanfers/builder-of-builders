# ADR 0010: Dois repositórios e córtex como ponto de entrada

- Status: aceita
- Camada: 0
- Registrada em: 28/12/2026

## Contexto

As definições e o código de automação têm ciclos diferentes, e o repositório Ansible já existe.

## Decisão

Dois repositórios, por enquanto: córtex, com as definições, e o repositório Ansible, que já existe e fica como está. O `contract.yaml` cita o role em `execucao.role`. A meta é o dev clonar só o córtex. Os MCPs que permitem isso estão no backlog; até lá, ele clona os dois.

## Por quê

Manter o Ansible como está evita migração. Um ponto de entrada único reduz o que o dev precisa conhecer.

## Consequências

MO-03, MO-04, MO-05 e MO-09 seguem como sugestão até confirmação.
