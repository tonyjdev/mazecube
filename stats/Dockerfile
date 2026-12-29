# Estadísticas del juego (ver README.md).
FROM python:3.14-slim

ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
WORKDIR /srv
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY app/ ./app/

# Los datos van en un volumen montado en /data; el servicio no se ejecuta como root.
RUN useradd --uid 10001 --no-create-home stats && install -d -o stats -g stats /data
USER stats
VOLUME /data
EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/healthz', timeout=4)"]

# Un solo proceso: los límites de frecuencia se llevan en memoria. Sin registro de accesos (llevaría las IP).
CMD ["uvicorn", "app.main:create_app", "--factory", "--host", "0.0.0.0", "--port", "8000", "--no-access-log", "--no-server-header"]
