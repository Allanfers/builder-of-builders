# Imagem em que o AWX executa os roles (execution environment). Contexto: raiz do repositório.
# Só o Ansible e o executor do AWX. Nenhuma collection: os roles usam o que já vem no Ansible (regra A11).
FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends git openssh-client dumb-init && rm -rf /var/lib/apt/lists/*
COPY ansible-redes/requirements.txt /tmp/
RUN pip install --no-cache-dir "$(grep -oE '^ansible-core==[0-9.]+' /tmp/requirements.txt)" ansible-runner==2.4.3 cryptography==51.0.1 \
 && mkdir -p /runner /home/runner && chgrp -R 0 /runner /home/runner && chmod -R g=u /runner /home/runner \
 && useradd -u 1000 -g 0 -d /home/runner runner
ENV HOME=/home/runner PYTHONDONTWRITEBYTECODE=1
WORKDIR /runner
USER 1000
ENTRYPOINT ["dumb-init", "--"]
CMD ["ansible-runner", "--version"]
