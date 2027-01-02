# Imagem em que o AWX executa os roles (execution environment). Contexto: raiz do repositório.
# Não leva o SDK da Azure, de propósito: o piloto só fala com o simulador.
FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends git openssh-client dumb-init && rm -rf /var/lib/apt/lists/*
COPY ansible-redes/requirements.txt ansible-redes/requirements.yml /tmp/
RUN pip install --no-cache-dir "$(grep -oE '^ansible-core==[0-9.]+' /tmp/requirements.txt)" ansible-runner==2.4.3 cryptography==51.0.1 "$(grep -E '^PyMySQL==' /tmp/requirements.txt)" \
 && ansible-galaxy collection install -r /tmp/requirements.yml -p /usr/share/ansible/collections \
 && mkdir -p /runner /home/runner && chgrp -R 0 /runner /home/runner && chmod -R g=u /runner /home/runner \
 && useradd -u 1000 -g 0 -d /home/runner runner
ENV HOME=/home/runner PYTHONDONTWRITEBYTECODE=1
WORKDIR /runner
USER 1000
ENTRYPOINT ["dumb-init", "--"]
CMD ["ansible-runner", "--version"]
