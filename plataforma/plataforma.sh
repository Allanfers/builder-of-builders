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

segredos() {
  mkdir -p "$LOCAL"; chmod 700 "$LOCAL"
  [ -f "$SEGREDOS" ] && return
  (umask 077; for n in AWX_ADMIN_SENHA AWX_PORTAL_SENHA MYSQL_ROOT_SENHA MYSQL_PORTAL_SENHA; do
    echo "$n=$(openssl rand -hex 16)"
  done > "$SEGREDOS")
}

cluster() {
  minikube start -p cortex --driver=docker --container-runtime=containerd --cpus=4 --memory=7g \
    --listen-address=127.0.0.1 --ports=127.0.0.1:8081:30080
}

imagens() {
  docker build -q -f plataforma/simulador/Dockerfile -t cortex-simulador:local .
  docker build -q -f plataforma/execucao/Dockerfile -t cortex-execucao:local .
  minikube -p cortex image load cortex-simulador:local cortex-execucao:local
}

awx() {
  # shellcheck disable=SC1090
  . "$SEGREDOS"
  k create namespace awx --dry-run=client -o yaml | k apply -f -
  k create secret generic awx-admin-password --from-literal=password="$AWX_ADMIN_SENHA" --dry-run=client -o yaml | k apply -f -
  # Na primeira vez o tipo AWX ainda não existe quando o recurso chega: a segunda tentativa resolve.
  k apply -k plataforma/awx || { k wait --for=condition=Established crd/awxs.awx.ansible.com --timeout=60s; k apply -k plataforma/awx; }
}

esperar() {
  echo "Esperando o AWX responder. Na primeira vez leva alguns minutos."
  for _ in $(seq 120); do
    # Durante a migração do banco o AWX redireciona; pronto é quando há um nó registrado e o pod de tarefas está de pé.
    if curl -fs -m 5 http://127.0.0.1:8081/api/v2/ping/ | grep -q '"instances":\[{' \
      && k get pods --no-headers 2>/dev/null | grep -qE 'awx-task.* 4/4 '; then return; fi
    sleep 10
  done
  echo "O AWX não respondeu em 20 minutos. Veja: $0 estado" >&2; return 1
}

configurar() { python3 plataforma/awx/configurar.py --ramo "$RAMO"; }

case "${1:-}" in
  instalar) segredos; cluster; imagens; awx; esperar; configurar; compor up -d --build --wait ;;
  ligar) cluster; esperar; compor up -d --wait ;;
  desligar) compor stop; minikube stop -p cortex ;;
  configurar) configurar ;;
  estado) docker stats --no-stream cortex cortex-portal cortex-mysql || true; k get pods; compor ps ;;
  senha) grep AWX_ADMIN_SENHA "$SEGREDOS" | cut -d= -f2 ;;
  *) echo "Uso: $0 instalar | ligar | desligar | configurar | estado | senha"; exit 2 ;;
esac
