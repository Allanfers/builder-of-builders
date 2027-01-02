# Contexto: raiz do repositório. Serve o simulador e o encaminhador dos pods de execução.
FROM python:3.12-slim
RUN pip install --no-cache-dir cryptography==51.0.1
WORKDIR /app
COPY ansible-redes/tests/simulador/arm.py simulador/arm.py
COPY plataforma/simulador/*.py ./
USER 1000
ENTRYPOINT ["python", "-u"]
