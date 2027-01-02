#!/usr/bin/env bash
# Roda dentro do container cortex-backup. Copia o banco de estado e prova que a cópia volta.
#   diario   copia agora e a cada 24 horas
#   copiar   copia agora
#   provar   restaura a cópia mais nova em um banco à parte, copia esse banco e compara as duas cópias
set -euo pipefail
BANCO=cortex_tst PROVA=cortex_prova GUARDAR=14
sql() { mysql -h mysql -u root -N -B "$@"; }
despejar() { mysqldump -h mysql -u root --single-transaction --triggers --routines --no-tablespaces --set-gtid-purged=OFF "$1"; }
# Duas cópias do mesmo conteúdo são idênticas, fora os comentários (data e nome do banco) e o conjunto de
# caracteres das colunas, que o MySQL passa a escrever por extenso depois de restaurar.
resumo() { grep -v '^-- ' | sed 's/ CHARACTER SET utf8mb4//g' | sha256sum; }

copiar() {
  local nome
  nome=/copias/$BANCO-$(date -u +%Y%m%dT%H%M%SZ).sql.gz
  umask 077
  despejar "$BANCO" | gzip > "$nome.parcial"
  gzip -dc "$nome.parcial" | tail -1 | grep -q 'Dump completed'
  mv "$nome.parcial" "$nome"
  find /copias -name "$BANCO-*.sql.gz" -printf '%T@ %p\n' | sort -rn | tail -n +$((GUARDAR + 1)) | cut -d' ' -f2- | xargs -r rm --
  echo "cópia pronta: $nome ($(stat -c %s "$nome") bytes)"
}

provar() {
  local nome antes depois tabelas
  nome=$(ls -1t /copias/$BANCO-*.sql.gz | head -1)
  sql -e "drop database if exists $PROVA; create database $PROVA character set utf8mb4 collate utf8mb4_0900_bin"
  gzip -dc "$nome" | mysql -h mysql -u root "$PROVA"
  antes=$(gzip -dc "$nome" | resumo) depois=$(despejar "$PROVA" | resumo)
  tabelas=$(sql -e "select count(*) from information_schema.tables where table_schema = '$PROVA' and table_type = 'BASE TABLE'")
  sql -e "drop database $PROVA"
  if [ "$antes" = "$depois" ] && [ "$tabelas" -gt 0 ]; then echo "restauração conferida: $tabelas tabelas iguais às da cópia $nome"
  else echo "o banco restaurado difere da cópia $nome" >&2; return 1; fi
}

case "${1:-}" in
  diario) while true; do copiar || echo "a cópia falhou" >&2; sleep 86400; done ;;
  copiar) copiar ;;
  provar) provar ;;
  *) echo "Uso: backup.sh diario | copiar | provar"; exit 2 ;;
esac
