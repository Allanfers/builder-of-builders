# Contexto: raiz do repositório.
FROM python:3.12-slim
COPY plataforma/portal/requirements.txt /tmp/
RUN pip install --no-cache-dir -r /tmp/requirements.txt
WORKDIR /app
COPY plataforma/portal/ ./
USER 1000
CMD ["uvicorn", "portal:app", "--host", "0.0.0.0", "--port", "8000"]
