import sqlite3
import time
from datetime import date, timedelta

import pytest
from fastapi.testclient import TestClient

from app import limits, main, store as store_module
from app.events import EVENTS
from app.limits import Limiter
from app.main import MAX_BODY, create_app
from app.store import Store

AUTH = ("tony", "una-clave-de-prueba")
SAMPLES = {
    "level_start": {"level": 3, "first": True},
    "level_complete": {"level": 3, "first": True, "seconds": 65, "turns": 9, "deaths": 2, "restarts": 1, "stars": 2},
    "level_quit": {"level": 3, "completed": False, "seconds": 20, "deaths": 4, "restarts": 0, "how": "menu"},
    "death": {"level": 3, "part": "outside", "cause": "spikes", "x": 6, "y": -3},
    "session": {"model": "Pixel 9", "android": "16", "locale": "es", "quality": 2, "fps": 59.5},
    "error": {"message": "Invalid call", "file": "res://scripts/game.gd", "line": 12, "model": "Pixel 9", "android": "16"},
}


def ev(kind, **changes):
    return {"type": kind, **SAMPLES[kind], **changes}


def batch(*events, n=1, **changes):
    return {"batch": f"{n:032x}", "version": "0.1.0", "code": 150, "edition": "demo", "channel": "play",
            "events": list(events), **changes}


@pytest.fixture
def client(tmp_path):
    with TestClient(create_app(tmp_path, *AUTH)) as c:
        yield c


def rows(client):
    return client.app.state.store.db.execute("SELECT type, data FROM events").fetchall()


def test_accepts_every_event(client):
    assert SAMPLES.keys() == EVENTS.keys()
    r = client.post("/v1/events", json=batch(*[ev(k) for k in SAMPLES]))
    assert r.json() == {"accepted": 6, "rejected": 0}
    assert len(rows(client)) == 6


@pytest.mark.parametrize("bad", [
    ev("level_start", level=0), ev("level_start", level=201), ev("level_start", level=True), ev("level_start", first=1),
    ev("level_start", player="abc"), {"type": "level_start", "level": 1}, {"type": "other"}, {"type": ["death"]}, 7,
    ev("death", cause="<script>"), ev("death", part="x"), ev("session", fps=float("inf")), ev("session", model="a\nb"), ev("session", android="33.V816.0.11"),
    ev("error", message="x" * 301),
])
def test_rejects_only_the_bad_event(client, bad):
    import json
    r = client.post("/v1/events", content=json.dumps(batch(bad, ev("death"))))
    assert r.json() == {"accepted": 1, "rejected": 1}


@pytest.mark.parametrize("body", [
    b"", b"{", b"[]", b"\xff\xfe\x00", b"[" * 60_000, b'{"events": []}',
])
def test_rejects_broken_bodies(client, body):
    assert client.post("/v1/events", content=body).status_code == 400


@pytest.mark.parametrize("change", [{"batch": "x"}, {"version": "1"}, {"channel": "otro"}, {"device_id": "abc"}, {"events": []}])
def test_rejects_bad_header(client, change):
    assert client.post("/v1/events", json={**batch(ev("death")), **change}).status_code == 400


def test_body_limit(client):
    assert client.post("/v1/events", content=b" " * (MAX_BODY + 1)).status_code == 413


def test_repeated_batch_counts_once(client):
    for _ in range(2):
        assert client.post("/v1/events", json=batch(ev("death"))).status_code == 200
    assert len(rows(client)) == 1


def test_rate_limit_per_ip(client):
    def send(ip):
        return client.post("/v1/events", content=b"", headers={"cf-connecting-ip": ip}).status_code
    assert [send("1.1.1.1") for _ in range(61)] == [400] * 60 + [429]
    assert send("2.2.2.2") == 400


def test_limiter_window_and_memory(monkeypatch):
    now = [0]
    monkeypatch.setattr(limits, "MAX_KEYS", 3)
    limiter = Limiter(1, 10, lambda: now[0])
    assert limiter.hit("a") and not limiter.hit("a")
    for key in "bcd":
        limiter.hit(key)
    assert len(limiter.hits) == 3
    now[0] = 10
    assert not limiter.blocked("d") and not limiter.hits


def test_daily_limit(client, monkeypatch):
    monkeypatch.setattr(store_module, "MAX_EVENTS_PER_DAY", 1)
    assert client.post("/v1/events", json=batch(ev("death"))).status_code == 200
    assert client.post("/v1/events", json=batch(ev("death"), n=2)).status_code == 503


def test_stores_no_ip_nor_batch_link(client, tmp_path):
    client.post("/v1/events", json=batch(*[ev("death", x=n) for n in range(50)]), headers={"cf-connecting-ip": "203.0.113.77"})
    stored = [data for _, data in rows(client)]
    assert stored != sorted(stored, key=lambda d: int(d.split('"x": ')[1].split(",")[0]))
    assert all(b"203.0.113.77" not in p.read_bytes() for p in tmp_path.rglob("*") if p.is_file())
    assert "batch" not in [c[1] for c in client.app.state.store.db.execute("PRAGMA table_info(events)")]


def test_maintenance(tmp_path):
    day = [date(2026, 1, 1)]
    s = Store(tmp_path / "stats.db", lambda: day[0])
    header = {k: v for k, v in batch().items() if k != "events"}
    s.add(header, [("death", SAMPLES["death"])])
    for n in range(10):
        day[0] = date(2026, 1, 1) + timedelta(n)
        s.maintain()
    assert s.db.execute("SELECT count(*) FROM batches").fetchone()[0] == 0
    copies = sorted((tmp_path / "backups").iterdir())
    assert len(copies) == 7 and copies[-1].name == "stats-2026-01-10.db"
    assert sqlite3.connect(copies[-1]).execute("SELECT count(*) FROM events").fetchone()[0] == 1
    day[0] = date(2027, 1, 1)
    s.maintain()
    assert s.db.execute("SELECT count(*) FROM events").fetchone()[0] == 1
    day[0] = date(2027, 1, 2)
    s.maintain()
    assert s.db.execute("SELECT count(*) FROM events").fetchone()[0] == 0


def test_summary(tmp_path):
    s = Store(tmp_path / "stats.db")
    header = {k: v for k, v in batch().items() if k != "events"}
    add = lambda n, *found, **h: s.add({**header, "batch": str(n), **h}, [(e.pop("type"), e) for e in found])
    add(1, *[ev("level_start") for _ in range(10)], ev("level_start", first=False))
    add(2, *[ev("level_complete", deaths=d, seconds=60 + d) for d in (1, 2, 9)], ev("level_complete", first=False, deaths=500))
    add(3, ev("level_quit"), ev("level_quit", completed=True), ev("death"), ev("death"), ev("death", cause="fall", x=1))
    add(4, *[ev("level_start", level=4) for _ in range(4)], channel="prueba", version="0.2.0")
    [level] = s.summary("play")["levels"]
    assert (level["reached"], level["passed"], level["staying"], level["share"], level["stuck"]) == (10, 3, 7, 0.7, True)
    assert (level["deaths"], level["seconds"], level["quits"]) == (2, 62, 1)
    assert (level["cause"], round(level["cause_share"], 2), level["cell"], level["cell_deaths"]) == ("spikes", 0.67, ("outside", 6, -3), 2)
    [other] = s.summary("", "0.2.0")["levels"]
    assert other["level"] == 4 and not other["stuck"]
    assert s.versions() == ["0.2.0", "0.1.0"]


def test_panel_needs_password(client):
    assert client.get("/").status_code == 401
    assert client.get("/", auth=("tony", "mal")).status_code == 401
    assert client.get("/", auth=("otro", AUTH[1])).status_code == 401
    assert client.get("/", auth=("ñ", "ñ")).status_code == 401
    assert client.get("/", auth=AUTH).status_code == 200
    for path in ("/docs", "/openapi.json"):
        assert client.get(path).status_code == 404


def test_panel_blocks_guessing(client):
    assert [client.get("/", auth=("tony", "mal")).status_code for _ in range(11)][-1] == 429
    assert client.get("/", auth=AUTH).status_code == 429
    assert client.get("/", auth=AUTH, headers={"cf-connecting-ip": "2.2.2.2"}).status_code == 200


def test_panel_closed_without_good_password(tmp_path, monkeypatch):
    monkeypatch.delenv("PANEL_USER", raising=False)
    monkeypatch.delenv("PANEL_PASSWORD", raising=False)
    with TestClient(create_app(tmp_path)) as c:
        assert c.get("/", auth=("", "")).status_code == 503
        assert c.get("/healthz").text == "ok"


def test_panel_escapes_and_shows(client):
    client.post("/v1/events", json=batch(ev("error", message="<script>alert(1)</script>"), *[ev(k) for k in SAMPLES]))
    r = client.get("/", auth=AUTH)
    assert "<script>" not in r.text and "&lt;script&gt;" in r.text
    assert "Pinchos" in r.text and "1:05" in r.text and "59,5" in r.text
    assert "default-src 'none'" in r.headers["content-security-policy"] and r.headers["cache-control"] == "no-store"
    assert "Todavía no hay datos" in client.get("/?canal=prueba", auth=AUTH).text
    assert client.get("/?version=' OR 1=1&canal=%22%3E", auth=AUTH).status_code == 200


def test_forgets_ips_without_more_visits(tmp_path, monkeypatch):
    monkeypatch.setattr(main, "PRUNE_EVERY", 0.02)
    with TestClient(create_app(tmp_path, *AUTH)) as c:
        per_ip = c.app.state.per_ip
        c.post("/v1/events", content=b"", headers={"cf-connecting-ip": "1.1.1.1"})
        assert "1.1.1.1" in per_ip.hits
        per_ip.window = 0
        time.sleep(0.3)
        assert not per_ip.hits
