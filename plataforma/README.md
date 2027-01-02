# Plataforma local

Um portal para pedir capacidades, o AWX para aprovar e executar, e um MySQL que guarda pedidos, execuções e estado. Tudo nesta máquina, com dados fictícios: as execuções falam com o simulador, nunca com a Azure.

```text
Navegador > portal (Docker) > AWX (Minikube) > roles > simulador (Minikube)
                 |                        |               |
                 +------- MySQL (Docker) -+--- coletor ---+
```

## Usar

Precisa de Docker, Minikube, Python com PyYAML, 7 GB de memória livre e 15 GB de disco. Em uso normal, medimos cerca de 3,5 GB no total.

```bash
plataforma/plataforma.sh instalar     # primeira vez; pode repetir
plataforma/plataforma.sh ligar
plataforma/plataforma.sh desligar     # libera a memória e mantém os dados
plataforma/plataforma.sh estado       # memória, pods e containers
plataforma/plataforma.sh senha        # senha do usuário admin do AWX
plataforma/plataforma.sh senha MYSQL_CONSULTA   # senha para ver o banco
plataforma/plataforma.sh backup       # copia o banco agora; já há uma cópia por dia
plataforma/plataforma.sh provar-backup          # restaura a última cópia à parte e compara
plataforma/plataforma.sh destravar ID MOTIVO    # fecha uma execução que parou no meio
python3 plataforma/fim_a_fim.py       # testa tudo ligado, em uns 4 minutos
```

| O quê | Onde |
|---|---|
| Portal | http://127.0.0.1:8080, com a identidade descrita em [DESIGN.md](portal/DESIGN.md) |
| AWX | http://127.0.0.1:8081, usuário `admin` |
| MySQL | `127.0.0.1:3307`, banco `cortex_tst`, usuário `consulta`, que só lê |

As senhas são geradas em `plataforma/.local/segredos.env`, fora do Git.

## Como um pedido anda

Cada capacidade tem um job template e um workflow no AWX, com o mesmo nome. As etapas vêm de `cortex/0-base/fluxos.yaml`.

1. O portal monta o formulário a partir do contrato publicado, confere os valores e envia ao workflow.
2. **Dry run:** o role lê o gateway e devolve um JSON com o que mudaria. Nada é alterado. O portal mostra o JSON.
3. **GMUD:** o job `common-gmud` abre a GMUD, por enquanto simulada, e entrega o número ao workflow.
4. **Aprovação:** uma pessoa confere e aprova no AWX. O usuário que o portal usa não pode aprovar.
5. **Execução:** o role abre o registro no banco, com a cópia de antes, e trava o gateway. Depois executa no simulador, confere e desfaz se falhar.
6. O coletor leva o resultado para as tabelas de estado e, em cada leitura, compara o gateway com o esperado.

Se uma execução cair no meio, o gateway fica travado. Confira o gateway antes de usar `destravar`.

## Publicar

```bash
plataforma/plataforma.sh publicar azure/app-gateway/ligar-ou-desligar-http2   # só esta, e o que mudou junto
plataforma/plataforma.sh publicar                                             # a base do AWX e todas
```

O AWX e o portal usam o que está no GitHub, no ramo de `CORTEX_RAMO` (padrão `plataforma-local`), e não os arquivos locais. A capacidade aparece no portal assim que o comando termina. Mudou `plataforma/execucao` ou `plataforma/simulador`? Rode também `plataforma.sh imagens`.

## Limites

- O AWX está parado na versão 24.6.1, de julho de 2024. Motivos e consequências no [ADR 0015](../cortex/docs/adr/0015-plataforma-local-awx-e-portal.md).
- Pedidos da mesma capacidade andam um por vez, até na simulação. Enquanto um espera aprovação, o próximo fica na fila do AWX.
- O portal não tem login.
- As cópias do banco ficam em `plataforma/.local/backup`, neste computador. Se o disco se perder, elas se perdem junto.
- O simulador guarda tudo na memória. Ao reiniciar, volta ao gateway de exemplo, e o que foi publicado antes aparece como drift.
