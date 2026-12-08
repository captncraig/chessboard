# Chessboard app

Static React app for an electronic chess board (BLE, Lichess Board API).

## Run

```sh
npm install
npm run dev      # dev server, also reachable from your phone on the LAN
npm run build    # static output in dist/
```

Note: Web Bluetooth and Lichess sign-in both need HTTPS (or localhost), so
on a phone use the GitHub Pages build (or a tunnel), not the LAN dev URL.

## Structure

- `src/router.ts` – hash routing (`#/board`, `#/seek`, ...), safe for static hosts
- `src/App.tsx` – shell: top bar + route switch
- `src/screens/Home.tsx` – home screen (status placeholders, mode buttons)
- `src/lichess/auth.ts` – Lichess OAuth (PKCE): sign in, token exchange, sign out
- `src/lichess/account.tsx` – React context with sign-in state and account info
- `src/screens/Placeholder.tsx` – stand-in for screens not built yet
