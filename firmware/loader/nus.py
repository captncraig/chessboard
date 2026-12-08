# Nordic UART Service over BLE (aioble), carrying "\n"-terminated text lines.
# Writes from the phone may split a line anywhere; outgoing lines are sent in
# 20-byte notifications.

import asyncio
import bluetooth
import aioble

_SVC = bluetooth.UUID("6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
_RX = bluetooth.UUID("6E400002-B5A3-F393-E0A9-E50E24DCCA9E")  # phone -> board
_TX = bluetooth.UUID("6E400003-B5A3-F393-E0A9-E50E24DCCA9E")  # board -> phone

_PACKET = 20


def device_name():
    mac = bluetooth.BLE().config("mac")[1]
    return "Chessboard-%02X%02X" % (mac[-2], mac[-1])


class Link:
    """One BLE peripheral link. Set on_line / on_connect to receive events."""

    def __init__(self):
        svc = aioble.Service(_SVC)
        self._tx = aioble.Characteristic(svc, _TX, read=True, notify=True)
        self._rx = aioble.Characteristic(svc, _RX, write=True, write_no_response=True, capture=True)
        aioble.register_services(svc)
        self.name = device_name()
        self.conn = None
        self.on_line = None  # fn(line)
        self.on_connect = None  # fn()

    @property
    def connected(self):
        return self.conn is not None and self.conn.is_connected()

    def send(self, line):
        """Send one line. Dropped silently when nobody is connected."""
        if not self.connected:
            return
        data = line.encode() + b"\n"
        try:
            for i in range(0, len(data), _PACKET):
                self._tx.notify(self.conn, data[i:i + _PACKET])
        except Exception as e:
            print("send failed:", e)

    async def run(self):
        while True:
            print("advertising as", self.name)
            conn = await aioble.advertise(250_000, name=self.name, services=[_SVC])
            print("connected:", conn.device)
            self.conn = conn
            if self.on_connect:
                self.on_connect()
            reader = asyncio.create_task(self._read())
            await conn.disconnected(timeout_ms=None)
            reader.cancel()
            self.conn = None
            print("disconnected")

    async def _read(self):
        buf = b""
        while True:
            _, data = await self._rx.written()
            buf += data
            while b"\n" in buf:
                raw, buf = buf.split(b"\n", 1)
                line = raw.decode().strip()
                if line and self.on_line:
                    try:
                        self.on_line(line)
                    except Exception as e:
                        print("line handler failed:", e)
