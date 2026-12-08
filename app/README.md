# Chessboard app

Static React app for an electronic chess board (BLE, Lichess Board API).

## Run

```sh
npm install
npm run dev      # dev server, also reachable from your phone on the LAN
npm run build    # static output in dist/
```

Note: Web Bluetooth needs HTTPS (or localhost), so phone testing of the
board link will need an HTTPS host (e.g. GitHub Pages) or a tunnel.

## Structure

- `src/router.ts` – hash routing (`#/board`, `#/seek`, ...), safe for static hosts
- `src/App.tsx` – shell: top bar + route switch
- `src/screens/Home.tsx` – home screen (status placeholders, mode buttons)
- `src/screens/Placeholder.tsx` – stand-in for screens not built yet
