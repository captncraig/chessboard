# The loader: always runs first, owns BLE, handles "U ..." update lines, and
# starts the updatable application from /app if it is healthy.
#
# Safe mode (loader only, app not started) when:
#   - the BOOTSEL button is held at power-on,
#   - the app failed to import or crashed,
#   - the previous boot never reached "healthy" (the app blocked the event loop
#     or the board was reset/power-cycled within HEALTHY_MS of starting it).
#
# App contract: /app/app.py (/app is put first on sys.path, so the app's other
# modules import normally; don't reuse the loader's module names: main, loader,
# nus, ota):
#   VERSION = "x.y.z"
#   async def run(link): ...
#       link.send(line), link.connected, link.name,
#       link.listen(on_line, on_connect=None)
# Lines starting with "U " never reach the app.

import asyncio
import os
import sys
import machine

import nus
import ota

LOADER_VERSION = "1"
HEALTHY_MS = 30_000
_MARKER = "/booting"


def _exists(p):
    try:
        os.stat(p)
        return True
    except OSError:
        return False


def _bootsel():
    try:
        import rp2
        return rp2.bootsel_button() == 1
    except Exception:
        return False


class Loader:
    def __init__(self):
        self.link = nus.Link()
        self.updater = ota.Updater(reboot=self._reboot_soon)
        self.app = None
        self.app_version = "none"
        self.safe_reason = None
        self._app_on_line = None
        self._app_on_connect = None
        self.link.on_line = self._on_line
        self.link.on_connect = self._on_connect

    # --- link plumbing: the app sets link.on_line, we intercept U lines ---

    def _on_connect(self):
        self.link.send(self.hello())
        if self._app_on_connect:
            self._app_on_connect()

    def _on_line(self, line):
        if line == "U" or line.startswith("U "):
            self.link.send(self.updater.handle(line))
        elif self._app_on_line:
            self._app_on_line(line)
        elif line == "Q":
            self.link.send(self.hello())
        else:
            self.link.send("E noapp " + (self.safe_reason or "no app running"))

    def hello(self):
        s = "I v1 fw=%s loader=%s" % (self.app_version, LOADER_VERSION)
        if self.safe_reason:
            s += " safe=" + self.safe_reason
        return s

    def _reboot_soon(self):
        async def later():
            await asyncio.sleep_ms(300)  # let the OK reply go out first
            machine.reset()
        asyncio.create_task(later())

    # --- app lifecycle ---

    def _load_app(self):
        if _bootsel():
            self.safe_reason = "button"
            return
        if _exists(_MARKER):
            os.remove(_MARKER)
            self.safe_reason = "unhealthy"
            return
        if not _exists("/app/app.py"):
            self.safe_reason = "noapp"
            return
        try:
            if "/app" not in sys.path:
                sys.path.insert(0, "/app")
            import app
        except Exception as e:
            sys.print_exception(e)
            self.safe_reason = "import"
            return
        self.app = app
        self.app_version = getattr(app, "VERSION", "?")

    async def _run_app(self):
        with open(_MARKER, "w") as f:
            f.write("1")
        healthy = asyncio.create_task(self._mark_healthy())
        try:
            await self.app.run(_AppLink(self))
            print("app returned")
        except Exception as e:
            sys.print_exception(e)
            self.safe_reason = "crash"
            self.link.send("E appcrash " + repr(e))
        healthy.cancel()
        self._clear_marker()
        self._app_on_line = None
        self._app_on_connect = None

    async def _mark_healthy(self):
        await asyncio.sleep_ms(HEALTHY_MS)
        self._clear_marker()

    def _clear_marker(self):
        if _exists(_MARKER):
            os.remove(_MARKER)

    async def run(self):
        self._load_app()
        print("loader", LOADER_VERSION, "app", self.app_version, "safe", self.safe_reason)
        tasks = [asyncio.create_task(self.link.run())]
        if self.app:
            tasks.append(asyncio.create_task(self._run_app()))
        else:
            tasks.append(asyncio.create_task(_blink_safe()))
        await asyncio.gather(*tasks)


class _AppLink:
    """What the app sees of the BLE link."""

    def __init__(self, loader):
        self._l = loader

    def send(self, line):
        self._l.link.send(line)

    @property
    def connected(self):
        return self._l.link.connected

    @property
    def name(self):
        return self._l.link.name

    def listen(self, on_line, on_connect=None):
        self._l._app_on_line = on_line
        self._l._app_on_connect = on_connect


async def _blink_safe():
    # Safe mode: double blink every second on the onboard LED.
    led = machine.Pin("LED", machine.Pin.OUT)
    while True:
        for _ in range(2):
            led.on()
            await asyncio.sleep_ms(80)
            led.off()
            await asyncio.sleep_ms(120)
        await asyncio.sleep_ms(600)
