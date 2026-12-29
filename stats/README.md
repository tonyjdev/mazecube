# Estadísticas del juego

Servicio que recibe los eventos del juego y los enseña en un panel con contraseña. El porqué y lo que se envía están en
[`docs/estadisticas.md`](../docs/estadisticas.md). Python (FastAPI) y SQLite, en un solo contenedor.

| Archivo | Qué hace |
|---|---|
| `app/events.py` | Lo que se acepta del juego. **Si se añade un dato, hay que revisar la política de privacidad** |
| `app/store.py` | Base de datos, limpieza y copia diarias, y resumen del panel |
| `app/limits.py` | Límites de frecuencia |
| `app/main.py` | Direcciones: `POST /v1/events`, `/` (panel) y `/healthz` |
| `app/panel.py`, `app/templates/` | El panel |

## Probar en local

```bash
cd stats
uv venv && uv pip install -r requirements-dev.txt
.venv/bin/python -m pytest
DATA_DIR=/tmp PANEL_USER=yo PANEL_PASSWORD=doce-letras-o-mas .venv/bin/uvicorn app.main:create_app --factory
```

## Desplegar en Dokploy

1. **Aplicación** nueva, *Provider* **Git**: `https://github.com/tonyjdev/mazecube.git`, rama `main`, *Build Path*
   `/stats`, *Watch Paths* `stats/**` (para que no se despliegue con cada cambio del juego).
2. *Build Type* **Dockerfile**, archivo `Dockerfile`.
3. *Environment*: `PANEL_USER` y `PANEL_PASSWORD` (12 caracteres o más; sin ella el panel no se abre). **Nunca en el
   repositorio, que es público.**
4. *Advanced → Volumes*: volumen `mazecube-stats` montado en `/data`. **Sin él se pierden los datos en cada despliegue.**
5. *Domains*: `stats.tonyj.dev`, puerto `8000`, igual que `tonyj.dev` (sin HTTPS: lo pone Cloudflare).
6. Dar de alta `stats.tonyj.dev` en Cloudflare igual que `tonyj.dev`.

Tiene que haber **una sola réplica**: SQLite y los límites de frecuencia no se reparten entre varias.

## Copias

Cada día se guarda una en `/data/backups` (las 7 últimas). Están en el mismo volumen: protegen de un fallo de la base de
datos, no de perder el servidor. Para recuperar una se para el servicio, se borran `stats.db-wal` y `stats.db-shm` y se
copia encima de `stats.db`.
