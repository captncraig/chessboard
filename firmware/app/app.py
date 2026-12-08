# Placeholder application: proves over-the-air updates work.
# Bump VERSION and change BLINK_MS, publish, update from the phone, and the
# onboard LED blinks at the new rate.
import asyncio
import machine

VERSION = "0.0.1"
BLINK_MS = 500


async def run(link):
    led = machine.Pin("LED", machine.Pin.OUT)
    identify = [0]

    def on_line(line):
        if line == "Q":
            link.send("I v1 fw=%s" % VERSION)
        elif line == "X":
            identify[0] = 20  # fast flicker for a couple of seconds
        else:
            link.send("E unknown " + line[:20])

    link.listen(on_line)

    while True:
        if identify[0]:
            identify[0] -= 1
            led.toggle()
            await asyncio.sleep_ms(100)
        else:
            led.toggle()
            await asyncio.sleep_ms(BLINK_MS)
