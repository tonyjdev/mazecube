"""Límites de frecuencia, en memoria. Las IP solo están aquí mientras dura la ventana; nunca se escriben."""
import threading
import time
from collections import OrderedDict

MAX_KEYS = 10_000


class Limiter:
    def __init__(self, limit, window, clock=time.monotonic):
        self.limit, self.window, self.clock = limit, window, clock
        self.hits = OrderedDict()
        self.lock = threading.Lock()

    def _current(self, key):
        now = self.clock()
        while self.hits and next(iter(self.hits.values()))[0] <= now - self.window:
            self.hits.popitem(last=False)
        return self.hits.get(key, (now, 0))

    def prune(self):
        """Olvida las IP cuya ventana ha terminado."""
        with self.lock:
            self._current(None)

    def blocked(self, key):
        with self.lock:
            return self._current(key)[1] >= self.limit

    def hit(self, key):
        """Cuenta uno. Devuelve False si se ha pasado del límite."""
        with self.lock:
            start, count = self._current(key)
            if count >= self.limit:
                return False
            if key not in self.hits and len(self.hits) >= MAX_KEYS:
                self.hits.popitem(last=False)
            self.hits[key] = (start, count + 1)
            return True
