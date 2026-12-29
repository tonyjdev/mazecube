"""Base de datos SQLite: guardar, limpiar, copiar y resumir."""
import json
import secrets
import sqlite3
import threading
from collections import Counter, defaultdict
from contextlib import closing
from datetime import date, timedelta
from pathlib import Path
from statistics import median

KEEP_DAYS = 365
KEEP_BATCHES_DAYS = 7
KEEP_BACKUPS = 7
MAX_EVENTS_PER_DAY = 200_000

# Se avisa de un nivel si no lo supera esta parte de quienes llegan, con un mínimo de gente.
STUCK_SHARE = 0.2
STUCK_MIN_PLAYERS = 5

SCHEMA = """
CREATE TABLE IF NOT EXISTS events (
    id INTEGER PRIMARY KEY,
    day TEXT NOT NULL,
    type TEXT NOT NULL,
    version TEXT NOT NULL,
    code INTEGER NOT NULL,
    edition TEXT NOT NULL,
    channel TEXT NOT NULL,
    data TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS events_type ON events (type, channel, version);
CREATE INDEX IF NOT EXISTS events_day ON events (day);
CREATE TABLE IF NOT EXISTS batches (id TEXT PRIMARY KEY, day TEXT NOT NULL) WITHOUT ROWID;
"""


class Full(Exception):
    """Se ha llegado al máximo de eventos por día."""


class Store:
    def __init__(self, path, today=date.today):
        self.path = Path(path)
        self.today = today
        self.lock = threading.Lock()
        self.db = sqlite3.connect(self.path, check_same_thread=False)
        self.db.execute("PRAGMA journal_mode=WAL")
        self.db.execute("PRAGMA secure_delete=ON")
        self.db.executescript(SCHEMA)

    def close(self):
        with self.lock:
            self.db.close()

    def add(self, header, events):
        """Guarda un envío. Devuelve False si ya había llegado."""
        day = self.today().isoformat()
        with self.lock, self.db:
            if self.db.execute("SELECT 1 FROM batches WHERE id = ?", (header["batch"],)).fetchone():
                return False
            stored = self.db.execute("SELECT count(*) FROM events WHERE day = ?", (day,)).fetchone()[0]
            if stored + len(events) > MAX_EVENTS_PER_DAY:
                raise Full
            self.db.execute("INSERT INTO batches VALUES (?, ?)", (header["batch"], day))
            # El id es aleatorio, no correlativo: el orden de la tabla no dice qué eventos llegaron juntos.
            self.db.executemany(
                "INSERT INTO events VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                [(secrets.randbits(63), day, kind, header["version"], header["code"], header["edition"],
                  header["channel"], json.dumps(data, ensure_ascii=False)) for kind, data in events])
        return True

    def maintain(self):
        """Limpieza y copia de cada día."""
        today = self.today()
        with self.lock, self.db:
            self.db.execute("DELETE FROM events WHERE day < ?", ((today - timedelta(KEEP_DAYS)).isoformat(),))
            self.db.execute("DELETE FROM batches WHERE day < ?", ((today - timedelta(KEEP_BATCHES_DAYS)).isoformat(),))
        folder = self.path.parent / "backups"
        folder.mkdir(exist_ok=True)
        partial = folder / "partial"
        partial.unlink(missing_ok=True)
        with self.lock, closing(sqlite3.connect(partial)) as copy:
            self.db.backup(copy)
        partial.replace(folder / f"stats-{today.isoformat()}.db")
        for old in sorted(folder.glob("stats-*.db"))[:-KEEP_BACKUPS]:
            old.unlink()

    def versions(self):
        with self.lock:
            found = [r[0] for r in self.db.execute("SELECT DISTINCT version FROM events")]
        return sorted(found, key=lambda v: [int(n) for n in v.split(".")], reverse=True)

    def summary(self, channel="", version=""):
        where, args = "1", []
        if channel:
            where, args = where + " AND channel = ?", [*args, channel]
        if version:
            where, args = where + " AND version = ?", [*args, version]
        with self.lock:
            rows = self.db.execute(f"SELECT type, day, version, data FROM events WHERE {where}", args).fetchall()

        by_type = defaultdict(list)
        days = defaultdict(Counter)
        for kind, day, event_version, data in rows:
            by_type[kind].append((event_version, json.loads(data)))
            days[day][kind] += 1
        return {
            "sessions": len(by_type["session"]),
            "players": sum(d["first"] and d["level"] == 1 for _, d in by_type["level_start"]),
            "completed": len(by_type["level_complete"]),
            "deaths": len(by_type["death"]),
            "errors_total": len(by_type["error"]),
            "last_day": max(days, default=None),
            "days": self._last_days(days),
            "levels": self._levels(by_type),
            "errors": self._errors(by_type["error"]),
            "devices": self._devices(by_type["session"]),
        }

    def _last_days(self, days, count=14):
        found = [(self.today() - timedelta(n)).isoformat() for n in reversed(range(count))]
        return [{"day": d, "sessions": days[d]["session"], "completed": days[d]["level_complete"]} for d in found]

    @staticmethod
    def _levels(by_type):
        reached, quits = Counter(), Counter()
        passed, causes, cells = defaultdict(list), defaultdict(Counter), defaultdict(Counter)
        for _, d in by_type["level_start"]:
            reached[d["level"]] += d["first"]
        for _, d in by_type["level_complete"]:
            if d["first"]:
                passed[d["level"]].append(d)
        for _, d in by_type["level_quit"]:
            quits[d["level"]] += not d["completed"]
        for _, d in by_type["death"]:
            causes[d["level"]][d["cause"]] += 1
            cells[d["level"]][(d["part"], d["x"], d["y"])] += 1

        levels = []
        for level in sorted(set(+reached) | set(passed) | set(+quits) | set(causes)):
            arrived, done = reached[level], passed[level]
            # Con el filtro de versión, alguien puede haber empezado en una y terminado en otra.
            staying = max(arrived - len(done), 0)
            share = staying / arrived if arrived else None
            total = causes[level].total()
            cause = causes[level].most_common(1)
            cell = cells[level].most_common(1)
            levels.append({
                "level": level, "reached": arrived, "passed": len(done), "staying": staying, "share": share,
                "stuck": arrived >= STUCK_MIN_PLAYERS and share >= STUCK_SHARE,
                "quits": quits[level], "deaths_total": total,
                "deaths": median(d["deaths"] for d in done) if done else None,
                "seconds": median(d["seconds"] for d in done) if done else None,
                "cause": cause[0][0] if cause else None, "cause_share": cause[0][1] / total if cause else None,
                "cell": cell[0][0] if cell else None, "cell_deaths": cell[0][1] if cell else None,
            })
        return levels

    @staticmethod
    def _errors(rows, limit=50):
        groups = defaultdict(lambda: {"count": 0, "versions": set(), "models": set()})
        for version, d in rows:
            group = groups[(d["message"], d["file"], d["line"])]
            group["count"] += 1
            group["versions"].add(version)
            group["models"].add(f"{d['model']} (Android {d['android']})")
        found = [{"message": m, "file": f, "line": n, "count": g["count"], "versions": sorted(g["versions"]),
                  "models": sorted(g["models"])} for (m, f, n), g in groups.items()]
        return sorted(found, key=lambda e: -e["count"])[:limit]

    @staticmethod
    def _devices(rows, limit=50):
        groups = defaultdict(list)
        for _, d in rows:
            groups[(d["model"], d["android"], d["quality"])].append(d["fps"])
        found = [{"model": m, "android": a, "quality": q, "sessions": len(f), "fps": median(f)}
                 for (m, a, q), f in groups.items()]
        return sorted(found, key=lambda e: e["fps"])[:limit]
