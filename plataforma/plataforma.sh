#!/usr/bin/env bash
# Liga, desliga e confere a plataforma local: AWX no Minikube, portal e MySQL no Docker.
set -euo pipefail
cd "$(dirname "$0")/.."
LOCAL=plataforma/.local
SEGREDOS=$LOCAL/segredos.env
export KUBECONFIG=$PWD/$LOCAL/kubeconfig
RAMO=${CORTEX_RAMO:-plataforma-local}
k() { minikube -p cortex kubectl -- -n awx "$@"; }
compor() { docker compose --env-file "$SEGREDOS" -f plataforma/docker-compose.yml "$@"; }

# Gera só as senhas que faltam.
segredos() {
  mkdir -p "$LOCAL/backup"; chmod 700 "$LOCAL" "$LOCAL/backup"
  (umask 077; touch "$SEGREDOS"
  for n in AWX_ADMIN_SENHA AWX_PORTAL_SENHA MYSQL_ROOT_SENHA MYSQL_PORTAL_SENHA MYSQL_EXECUCAO_SENHA MYSQL_COLETOR_SENHA MYSQL_CONSULTA_SENHA REGISTRO_CHAVE; do
    grep -q "^$n=" "$SEGREDOS" || echo "$n=$(openssl rand -hex 16)" >> "$SEGREDOS"
  done)
}

# Roda o gerador do banco como administrador, dentro da imagem do portal.
no_banco() {
  compor run --rm -T --no-deps -v "$PWD/$SEGREDOS:/plataforma/.local/segredos.env:ro" -e CORTEX_BANCO_USUARIO=root \
    -e CORTEX_BANCO_SENHA="$(grep '^MYSQL_ROOT_SENHA=' "$SEGREDOS" | cut -d= -f2)" --user "$(id -u)" coletor python /banco/cortex_banco.py "$@"
}

banco() {
  compor build -q portal
  compor up -d --wait mysql
  if ! compor exec -T mysql sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -u root -N -e "show tables from cortex_tst"' 2>/dev/null | grep -q .; then
    no_banco criar
  fi
  no_banco atualizar
  no_banco usuarios
}

cluster() {
  minikube start -p cortex --driver=docker --container-runtime=containerd --cpus=4 --memory=7g \
    --listen-address=127.0.0.1 --ports=127.0.0.1:8081:30080
}

imagens() {
  docker build -q -f plataforma/simulador/Dockerfile -t cortex-simulador:local .
  docker build -q -f plataforma/execucao/Dockerfile -t cortex-execucao:local .
  minikube -p cortex image load cortex-simulador:local cortex-execucao:local
  docker image rm cortex-simulador:local cortex-execucao:local >/dev/null   # o cluster já tem a cópia dele
}

awx() {
  # shellcheck disable=SC1090
  . "$SEGREDOS"
  k create namespace awx --dry-run=client -o yaml | k apply -f -
  k create secret generic awx-admin-password --from-literal=password="$AWX_ADMIN_SENHA" --dry-run=client -o yaml | k apply -f -
  # Na primeira vez o tipo AWX ainda não existe quando o recurso chega: a segunda tentativa resolve.
  k apply -k plataforma/awx || { k wait --for=condition=Established crd/awxs.awx.ansible.com --timeout=60s; k apply -k plataforma/awx; }
}

esperar() { python3 plataforma/awx/configurar.py --so-esperar; }

# Sem argumento, publica tudo. Com dominio/tecnologia/capacidade, só ela e o que mudou junto.
publicar() {
  segredos
  no_banco atualizar < /dev/null
  no_banco publicadas < /dev/null > "$LOCAL/publicadas.json"
  python3 plataforma/awx/configurar.py --ramo "$RAMO" --publicadas "$LOCAL/publicadas.json" --saida "$LOCAL/publicacao.json" ${1:+--so "$1"}
  no_banco publicar < "$LOCAL/publicacao.json"
}

case "${1:-}" in
  instalar) segredos; cluster; imagens; awx; banco; esperar; compor up -d --wait; publicar ;;
  ligar) segredos; cluster; esperar; compor up -d --wait ;;
  desligar) compor stop; minikube stop -p cortex ;;
  publicar) publicar "${2:-}" ;;
  banco) segredos; banco ;;
  imagens) imagens ;;
  backup) compor exec -T backup bash /backup.sh copiar ;;
  provar-backup) compor exec -T backup bash /backup.sh provar ;;
  destravar) no_banco destravar "${2:?ID da execução}" --motivo "${3:?motivo}" ;;
  estado) docker stats --no-stream cortex cortex-portal cortex-mysql cortex-coletor cortex-registro cortex-backup || true; k get pods; compor ps ;;
  senha) grep "^${2:-AWX_ADMIN}_SENHA=" "$SEGREDOS" | cut -d= -f2 ;;
  *) echo "Uso: $0 instalar | ligar | desligar | publicar [dominio/tecnologia/capacidade] | imagens | banco | estado | senha [MYSQL_CONSULTA] | backup | provar-backup | destravar ID MOTIVO"; exit 2 ;;
esac
