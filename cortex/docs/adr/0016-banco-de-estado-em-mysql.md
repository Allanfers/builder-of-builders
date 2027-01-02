# ADR 0016: Banco de estado em MySQL, com tabelas por tecnologia

- Status: proposta
- Camada: 0 e 2
- Registrada em: 02/01/2027

## Contexto

O piloto guardava o estado em um PostgreSQL local, com uma só tabela de drift, uma de histórico e uma de execuções para todas as tecnologias. Na plataforma local (ADR 0015), o registro de cada execução ficava em arquivos JSON em um volume do cluster, sem backup. Um erro em uma tabela comum atingia todas as tecnologias, e perder o volume perdia a cópia de antes de cada mudança.

## Decisão

1. Pedidos, execuções e estado ficam no mesmo MySQL 8.4. O AWX mantém o PostgreSQL dele.
2. O nome da tabela segue as camadas:

   | Tabela | Nome |
   |---|---|
   | Recurso principal | `tb_<domínio>__<tecnologia>` |
   | Sub-recurso | `tb_<domínio>__<tecnologia>__rec_<sub-recurso>` |
   | Herdada da base | `tb_<domínio>__<tecnologia>__base_<nome>` |
   | Só da base | `tb_base__catalogo_<nome>` |
   | Do portal | `tb_portal__<nome>` |
   | Consulta de um domínio ou de todos | `vw_<domínio>__<nome>`, `vw_base__<nome>` |

3. A base define quatro tabelas, e cada tecnologia recebe as suas: `base_execucoes`, `base_drift_esperado`, `base_drift_desvios` e `base_historico`.
4. Toda linha de recurso diz o `ambiente`, o `escopo` e o `id_raiz`. Cada ambiente tem o próprio banco. Hoje só existe o `cortex_tst`.
5. Uma execução altera uma raiz. O registro é aberto antes da mudança e trava a raiz até terminar.
6. Uma coleta altera um escopo. Recurso que some é marcado como removido, nunca apagado. Leitura que falha, vem vazia ou traz outro escopo não altera nada.
7. Execução terminada e histórico não aceitam alteração nem exclusão.
8. Há uma cópia por dia, e a restauração é provada com `plataforma.sh provar-backup`.

## Por quê

- Um estado por tecnologia segue a herança do ADR 0001: a base define o formato e a tecnologia guarda os dados dela.
- No Terraform, o tamanho do estado define o alcance de um erro. Aqui a tabela junta todos os gateways, então quem limita esse alcance é a raiz, na execução, e o escopo, na coleta.
- Registrar antes de mudar preserva a cópia de antes mesmo se a execução cair no meio.
- As views mostram o domínio ou o todo sem juntar os dados em uma tabela.

## Consequências

- Cada tecnologia nova acrescenta quatro tabelas, além das dela. Hoje são 62 tabelas.
- Tabela não é barreira de acesso. O usuário `execucao` grava nas execuções de todas as tecnologias. Separar por tecnologia pede um usuário para cada uma.
- **Execução que cai no meio deixa a raiz travada.** Uma pessoa confere o recurso e libera com `plataforma.sh destravar`.
- Sem o banco, nenhuma capacidade executa.
- **As cópias ficam no mesmo computador.** Falta escolher um destino externo.
- Mudar um `technology.yaml` muda o DDL, mas ainda não há migração para uma tabela que já tem dados.
- Erro de formato barrado antes do role não vira registro no banco.
- Falta cruzar com o banco que já existe na empresa (ADR 0002).
