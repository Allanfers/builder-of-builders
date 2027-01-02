#!/usr/bin/env bash
# Roda dentro do container cortex-backup. Copia o banco de estado e prova que a cópia volta.
#   diario   copia agora e a cada 24 horas
#   copiar   copia agora
#   provar   restaura a cópia mais nova em um banco à parte e compara linha por linha
set -euo pipefail
BANCO=cortex_tst PROVA=cortex_prova GUARDAR=14
sql() { mysql -h mysql -u root -N -B "$@"; }

copiar() {
  local nome
  nome=/copias/$BANCO-$(date -u +%Y%m%dT%H%M%SZ).sql.gz
  umask 077
  mysqldump -h mysql -u root --single-transaction --triggers --routines --no-tablespaces --set-gtid-purged=OFF "$BANCO" | gzip > "$nome.parcial"
  gzip -dc "$nome.parcial" | tail -1 | grep -q 'Dump completed'
  mv "$nome.parcial" "$nome"
  find /copias -name "$BANCO-*.sql.gz" -printf '%T@ %p\n' | sort -rn | tail -n +$((GUARDAR + 1)) | cut -d' ' -f2- | xargs -r rm --
  echo "cópia pronta: $nome ($(stat -c %s "$nome") bytes)"
}

somas() {
  sql -e "select table_name from information_schema.tables where table_schema = '$1' and table_type = 'BASE TABLE' order by 1" \
    | sed "s/.*/checksum table $1.\`&\`;/" | sql | sed "s/^$1\.//"
}

provar() {
  local nome antes depois
  nome=$(ls -1t /copias/$BANCO-*.sql.gz | head -1)
  sql -e "drop database if exists $PROVA; create database $PROVA character set utf8mb4 collate utf8mb4_0900_bin"
  gzip -dc "$nome" | mysql -h mysql -u root "$PROVA"
  antes=$(somas $BANCO) depois=$(somas $PROVA)
  sql -e "drop database $PROVA"
  if [ "$antes" = "$depois" ]; then echo "restauração conferida: $(wc -l <<< "$depois") tabelas iguais, de $nome"
  else diff <(echo "$antes") <(echo "$depois") || true; echo "a restauração não bate. Se algo foi gravado depois da cópia, copie de novo." >&2; return 1; fi
}

case "${1:-}" in
  diario) while true; do copiar || echo "a cópia falhou" >&2; sleep 86400; done ;;
  copiar) copiar ;;
  provar) provar ;;
  *) echo "Uso: backup.sh diario | copiar | provar"; exit 2 ;;
esac
