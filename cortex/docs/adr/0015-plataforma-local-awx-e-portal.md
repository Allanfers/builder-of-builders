# ADR 0015: Plataforma local do piloto, com AWX, portal e MySQL

- Status: proposta
- Camada: 0 e 3
- Registrada em: 02/01/2027

## Contexto

Os 25 roles do Application Gateway só rodavam por linha de comando. Faltava um lugar para uma pessoa pedir uma capacidade, outra aprovar e as duas verem o resultado.

## Decisão

1. Os roles executam no AWX 24.6.1, instalado pelo AWX Operator em um Minikube com driver Docker.
2. Cada capacidade com role vira um fluxo no AWX: simular, aprovar e executar.
3. Um portal web lê os `contract.yaml`, monta o formulário e envia o pedido ao AWX. Ele não aprova.
4. O portal guarda os pedidos em MySQL. O estado dos recursos continua no banco de estado (ADR 0002).
5. Tudo atende só em `127.0.0.1` e fala só com o simulador.
6. O código fica em `plataforma/`, fora de `cortex/`.

## Por quê

- O Ansible Automation Platform, sucessor do Ansible Tower, pede assinatura, RHEL e 16 GB de RAM. O AWX é o projeto aberto de origem.
- O operator é a instalação que o projeto AWX recomenda. Docker Compose é só para desenvolvimento.
- O formulário sai do contrato, então capacidade nova aparece sem mexer no portal.
- O AWX exige PostgreSQL. O MySQL atende só o portal.

## Consequências

- **O AWX não tem versão nova desde 02/07/2024** e os lançamentos estão pausados. Não deve ir para produção sem rever a escolha.
- O portal não tem login: `solicitante` é o que a pessoa digita. Uso com mais gente pede autenticação.
- Há três bancos: PostgreSQL do AWX, PostgreSQL de estado e MySQL do portal.
- O registro de cada execução fica em um volume do cluster e ainda não vai para o banco de estado.
- Falta o time confirmar onde as automações executam (INF-ANS-23).
