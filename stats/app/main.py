"""Servicio de estadísticas: recibe los eventos del juego y los enseña en un panel con contraseña."""
import asyncio
import json
import logging
import os
import secrets
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import Depends, FastAPI, HTTPException, Request, Response
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import HTMLResponse, JSONResponse, PlainTextResponse
from fastapi.security import HTTPBasic, HTTPBasicCredentials
from fastapi.templating import Jinja2Templates

from . import events, panel
from .limits import Limiter
from .store import Full, Store

MAX_BODY = 64 * 1024
MIN_PASSWORD = 12
DAY = 24 * 60 * 60
PRUNE_EVERY = 60
PANEL_HEADERS = {
    "Cache-Control": "no-store",
    "Content-Security-Policy": "default-src 'none'; style-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
    "Referrer-Policy": "no-referrer",
    "X-Content-Type-Options": "nosniff",
    "X-Robots-Tag": "noindex",
}
HERE = Path(__file__).parent
log = logging.getLogger("uvicorn.error")


def client_ip(request):
    """La pone Cloudflare. Quien llegue sin pasar por él puede inventársela: para eso está el límite global."""
    return request.headers.get("cf-connecting-ip") or (request.client.host if request.client else "")


async def read_body(request):
    body = bytearray()
    async for chunk in request.stream():
        body += chunk
        if len(body) > MAX_BODY:
            raise HTTPException(413)
    return bytes(body)


def create_app(data_dir=None, user=None, password=None):
    store = Store(Path(data_dir or os.environ.get("DATA_DIR", "/data")) / "stats.db")
    user = user or os.environ.get("PANEL_USER", "")
    password = password or os.environ.get("PANEL_PASSWORD", "")
    per_ip, overall = Limiter(60, 600), Limiter(1200, 60)
    failures = Limiter(10, 600)
    templates = Jinja2Templates(HERE / "templates")
    templates.env.filters.update(panel.FILTERS)
    basic = HTTPBasic(auto_error=False)

    async def maintain():
        while True:
            try:
                await run_in_threadpool(store.maintain)
            except Exception:
                log.exception("Ha fallado la limpieza diaria")
            await asyncio.sleep(DAY)

    async def forget_ips():
        # Aunque no llegue nadie más: la política dice que las IP solo se usan unos minutos.
        while True:
            await asyncio.sleep(PRUNE_EVERY)
            per_ip.prune()
            failures.prune()

    @asynccontextmanager
    async def lifespan(_app):
        tasks = [asyncio.create_task(maintain()), asyncio.create_task(forget_ips())]
        yield
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)
        store.close()

    app = FastAPI(lifespan=lifespan, docs_url=None, redoc_url=None, openapi_url=None)
    app.state.store = store
    app.state.per_ip = per_ip

    def signed_in(request: Request, given: HTTPBasicCredentials | None = Depends(basic)):
        if not user or len(password) < MIN_PASSWORD:
            raise HTTPException(503, "Falta PANEL_USER o PANEL_PASSWORD (12 caracteres o más).")
        ip = client_ip(request)
        if failures.blocked(ip):
            raise HTTPException(429)
        if given:
            same_user = secrets.compare_digest(given.username.encode(), user.encode())
            if secrets.compare_digest(given.password.encode(), password.encode()) and same_user:
                return
            failures.hit(ip)
        raise HTTPException(401, headers={"WWW-Authenticate": 'Basic realm="Estadisticas", charset="UTF-8"'})

    @app.get("/healthz")
    def healthz():
        return PlainTextResponse("ok")

    @app.post("/v1/events")
    async def receive(request: Request):
        # 4xx: el juego descarta el envío. 429 y 5xx: lo reintenta más tarde.
        if not per_ip.hit(client_ip(request)) or not overall.hit(""):
            raise HTTPException(429)
        try:
            parsed = events.parse(json.loads(await read_body(request)))
        except (ValueError, RecursionError):
            parsed = None
        if parsed is None:
            raise HTTPException(400)
        header, good, rejected = parsed
        try:
            await run_in_threadpool(store.add, header, good)
        except Full:
            raise HTTPException(503) from None
        return JSONResponse({"accepted": len(good), "rejected": rejected})

    @app.get("/", response_class=HTMLResponse, dependencies=[Depends(signed_in)])
    def show(request: Request, canal: str = "play", version: str = ""):
        return templates.TemplateResponse(request, "panel.html", {
            "s": store.summary(canal, version), "channel": canal, "version": version, "versions": store.versions(),
        }, headers=PANEL_HEADERS)

    @app.get("/panel.css")
    def css():
        return Response((HERE / "templates/panel.css").read_bytes(), media_type="text/css")

    return app
