# Board firmware (Pico 2 W, MicroPython)

Two parts:

- `loader/`: installed **once over USB**, never replaced over the air. Owns Bluetooth (Nordic UART,
  advertised as `Chessboard-XXXX`), handles the `U ...` update commands, and starts the app.
- `app/`: the updatable application, installed to `/app` on the board over the air. For now it only
  blinks the onboard LED (`BLINK_MS`) so you can see an update land.

## One-time USB install (from a laptop that allows the Pico)

1. Hold BOOTSEL, plug in, and copy the MicroPython **Pico 2 W** (`RPI_PICO2_W`) `.uf2` from
   <https://micropython.org/download/RPI_PICO2_W/> onto the `RP2350` drive.
2. Install the BLE library and the loader:
   ```sh
   pip install mpremote
   mpremote mip install aioble
   mpremote cp firmware/loader/main.py firmware/loader/loader.py firmware/loader/nus.py firmware/loader/ota.py :
   mpremote reset
   ```
   The app is optional here; without it the loader starts in safe mode and waits for an update.
   (`mpremote mkdir :app` + `mpremote cp firmware/app/app.py :app/app.py` installs it directly.)

After this the board should never need USB again.

## Updating over the air

Every push to `master` that touches `firmware/app/` redeploys Pages with the app files and a
`firmware/manifest.json`. Open <https://captncraig.github.io/chessboard/ota.html> in **Bluefy** (iPhone)
or desktop Chrome, tap **Connect**, pick the board, then **Install update**. The page uploads every file,
the board checks size and SHA-256, moves them into `/app` and reboots. Change `BLINK_MS` and bump `VERSION`
in `app/app.py` to try it.

## Safe mode

The loader skips the app (and double-blinks the LED) when:

- BOOTSEL is held at power-on,
- `/app/app.py` is missing, fails to import, or raises,
- the previous start never ran 30 s with a responsive event loop (a hang: power-cycle once and the next
  boot is safe mode).

Bluetooth and updates keep working in safe mode, and the hello line says why: `I v1 fw=none loader=1 safe=noapp`.

## Update protocol

Lines over the same UART as the board protocol; each command gets exactly one `U OK ...` / `U ERR ...` reply.

| Command | Meaning |
|---|---|
| `U BEGIN <path> <size> <sha256>` | start a file, path relative to `/app` (no `..`, max 64 chars) |
| `U D <base64>` | data, in order (the page sends 96 bytes per line); reply `U OK <bytes so far>` |
| `U END` | close the file, check size and hash, stage it |
| `U COMMIT` | move all staged files into `/app` |
| `U ABORT` | drop staged files |
| `U LS` | `U OK LS app.py:823 ...` |
| `U REBOOT` | reset after the reply goes out |

## App contract

`/app/app.py` defines `VERSION` and `async def run(link)`. `link.send(line)`, `link.connected`, `link.name`,
`link.listen(on_line, on_connect=None)`. `/app` is first on `sys.path`; don't name app modules `main`,
`loader`, `nus` or `ota`.

## Tests

`python3 -m unittest discover -s firmware/tests` runs the update protocol against a temp folder (CI does too).
