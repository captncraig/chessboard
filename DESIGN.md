# Electronic chessboard: design overview

A physical chessboard that reads piece positions and lights squares, paired over Bluetooth with a
static web app on an iPhone, for playing on Lichess (Board API), solving puzzles, and over-the-board games.

Live app: https://captncraig.github.io/chessboard/ (deployed from `app/` by `.github/workflows/pages.yml`)

## Repo map

| Path | What |
|---|---|
| `app/` | Web app: Vite + React + TypeScript, static, hash routing |
| `scad/` | OpenSCAD models (`params.scad`, `frame.scad`, `border.scad`, `caps.scad`, `assembly.scad`, `render.sh`); `scad/out/` rendered by CI |
| `.github/workflows/` | `pages.yml` deploys the app; `scad.yml` renders models on changes to `master` |

## Hardware

- **Controller:** Raspberry Pi Pico 2 W (RP2350, Bluetooth LE). Firmware planned in MicroPython (`aioble`, `asyncio`).
- **Board:** 8 tiles of 2×4 squares; each tile has a TLA2528 8-channel I2C ADC. All 8 on one bus, address set by
  the ADDR resistor (address = tile position). Each 4×4 frame quarter holds exactly two tiles.
- **Piece ID:** each of the 12 piece types (colour + type) has a unique resistor, read through magnetic pin
  connectors. Pieces are lifted and set, never slid. Keep readings ratiometric (divider powered from the
  ADC's AVDD); watch contact resistance shifting readings between bands. Values in the table below.
- **LEDs:** NeoPixels, 4 per square (256 total), wired in an irregular order: firmware maps (square, corner) → index.
  Needs a global brightness/current cap (full white ≈ 15 A), ideally a level shifter on data, and LED power kept
  away from the sensing supply.
- **Mounting:** tile PCBs screw from below into M3×4 heat-set inserts in the frame's dog holes (through holes;
  the screws block light).

### Piece resistors

Each piece's resistor sits on top of a 10k pull-down to ground, with the divider powered from the ADC's
reference, so the reading is `4095 × 10k / (R + 10k)` on a 12-bit ADC (the same at 3.3 V or 5 V). All values are
JLC Basic parts. Each 18-disc panel of piece bases holds 4 pawns plus 1 rook, knight, bishop, queen and king of
one colour.

| ID | Piece | Letter | Resistor | Expected reading |
|---:|---|:-:|---:|---:|
| 1 | Black queen | `q` | 200k | 195 |
| 2 | Black pawn | `p` | 51k | 671 |
| 3 | Black rook | `r` | 33k | 953 |
| 4 | Black knight | `n` | 22k | 1280 |
| 5 | Black king | `k` | 15k | 1638 |
| 6 | White bishop | `B` | 12k | 1862 |
| 7 | Black bishop | `b` | 10k | 2048 |
| 8 | White pawn | `P` | 5.1k | 2713 |
| 9 | White rook | `R` | 3.3k | 3080 |
| 10 | White knight | `N` | 2.2k | 3357 |
| 11 | White king | `K` | 1.5k | 3562 |
| 12 | White queen | `Q` | 510 Ω | 3897 |
| – | Empty square | `.` | – | 0 |
| – | Shorted connector | `?` | – | ~4095 |

The firmware classifies a reading by the nearest expected value, with band edges at the midpoints between
neighbours. Readings too far from any band (to be tuned in raw mode) report `?`. The tightest gaps are
White bishop / Black bishop (186) and White knight / White king (205).

## Board ↔ app protocol (v1)

Nordic UART Service over BLE, advertised as `Chessboard-XXXX`. ASCII lines ending in `\n`, split into ≤20-byte
packets anywhere. Squares are always ordered a1, b1 … h8.

- Board → app: `I v1 fw=<ver> tiles=<hexmask>` (hello) · `S <64 chars>` (state on change: `.` empty,
  `PNBRQK`/`pnbrqk`, `?` unreadable, `!` tile fault) · `R <tile> <8×4 hex>` (raw mode) · `E <code> <text>`
- App → board: `L <64 chars>` (LED colour per square: `. R P W G B Y`, lowercase = firmware-animated pulse) ·
  `B <0-255>` brightness · `Q` query · `X` identify · `M normal|raw|walk`
- Firmware does light debouncing (2 equal scans) and owns the LEDs while disconnected. All chess logic is in the app.
- Firmware update: `U ...` lines (see `firmware/README.md`); app lines never start with `U`.
- Planned: `A`/`LA` for an optional side piece slot, `L4` per-corner colours.

## App architecture

1. **Transport:** `connect / disconnect / send(line) / onLine / onStatus`, passing protocol text lines.
   Implementations: Web Bluetooth (desktop Chrome, Bluefy on iPhone; Safari has no Web Bluetooth), in-app
   simulator, optional second-tab simulator, record/replay for tests. (USB Web Serial is out: the dev laptop blocks the Pico.)
2. **Physical board:** settled 64-square state (settle ~150–250 ms, tune in raw mode).
3. **Sync engine:** for each expected position, precompute a lookup table keyed by the 64-char board string:
   terminal states → legal move (4 per promotion); partial states (pieces in hand) → highlights. After each settled
   reading: equals expected → idle; terminal → commit move; partial → highlights; contains `?` → wait / "reseat
   piece"; anything else → `guide()` back to the expected position. Moves are committed to Lichess only on an exact,
   settled terminal match.
4. **`guide(target, physical, inHand)`:** per piece type, match surplus pieces to needed squares (stable across
   updates). Used for setup, puzzles, playing the opponent's move and out-of-sync recovery.
5. **Modes** (Lichess game, puzzle, over the board) feed a read-only `GameView` (names, clocks, board, one status line).

**LED colours:** your move: origin green, legal targets blue, captures red or yellow (undecided). Guidance:
wrong place purple, remove red, target for piece in hand white, bring from off-board yellow. Gestures: armed =
whole board flashing red; opponent draw offer = centre squares pulsing blue; success = brief green flash.

**Gestures:** both kings moved onto the centre squares = draw offer/accept (both kings must move, so a
misplaced king move can't trigger it). Arm → whole-board red flash → lift and re-place your own king to confirm;
anything else, a timeout or an opponent move cancels. Never used for resigning. Over the board, a DGT-style
king-colour convention could record results.

## Lichess decisions

- **Sign-in:** OAuth PKCE from the static app (done). `client_id` `captncraig-chessboard`; scopes `board:play
  puzzle:read puzzle:write challenge:read challenge:write`. Token in `localStorage` (~1 year, no refresh).
- **Seeks:** Board API seeks are rapid/classical/correspondence only (blitz only via challenges or AI).
- **In game:** ignore chat; opponent draw offers show a non-blocking banner (+ blue centre pulse); takebacks
  auto-declined with one chat message per game; "Claim victory" when the opponent leaves.
- **Startup:** resume the game this app was playing; show a banner for other real-time games; ignore
  correspondence. Seek must ignore games that existed before the seek; block seeking during a real-time game.
- **Analysis:** link out to Lichess (game page, `/analysis/pgn/…` for over-the-board, `/training/<id>`, and
  analysis at the FEN after a wrong puzzle move). **No engine in the app**: never available during Lichess games.

## Screens

Home (board + Lichess status, Seek / Over the board / Puzzles) · Board (pair, identify, brightness, simulator
toggle, debug: live grid, raw readings, LED walk, wiring check) · Game (shared) · Seek · Over-the-board setup ·
Puzzles · Settings.

## Firmware updates

The laptop blocks USB to the Pico, so updates go over the air. **Basic version built** (`firmware/`, see its
README): a plain-file loader (installed once over USB, owns BLE, `U ...` commands, safe mode) and an app in `/app`,
updated from `ota.html` on Pages. Still to do from the full plan: freeze the loader into the `.uf2`, rollback to the
previous app, larger BLE packets for speed, and moving the update UI into the app. Full plan: a custom MicroPython `.uf2` with a frozen
BLE loader (flashed once from another laptop) that can't be overwritten; application `.py` files published on
Pages under `/firmware/` with a manifest and pushed by the app over Bluetooth. Stage → verify checksums → swap,
with automatic rollback after repeated failed starts and a safe-mode board gesture at power-on. A BLE REPL console
in the app's debug screen for quick experiments.

## Mechanical (scad/)

- 45 mm squares, 3 mm walls, 20 mm border, alignment dogs at every intersection. Caps (face plate, light-blocking
  block, diffuser ring, connector hole) printed face-down, 16 per plate.
- Frame (grid) printed in four identical quarters; its outer wall runs 3 mm past the outer square line, with a
  2 mm flange out to 13 mm.
- Border is separate, split 2/4/2 per edge: four corner Ls (110 mm arms) and four 4-square sides (180 mm), seams
  on the 2 and 6 lines, two squares from the frame seams; printed face-down (inlaid notation; `text_style` inlay
  or raised). Its underside has a rebate for the flange, with a boss per square through the flange holes. Fixed
  with glue (bosses as locating pins) or `fasten = "screws"`: M3 screws + DIN 9021 washers from below into M3×4
  inserts in the bosses. A 15 mm skirt below it is the standoff rim.
- Control pod idea: a separate box bolted across the seam at a4/a5 with USB-C and maybe the side piece slot; the
  Pico under the board inside the rim, near that edge.

## Status

Done: app shell, Pages deploy, Lichess sign-in; models split into frame/caps with plates and CI renders.

Next, roughly in order:
1. App: cache account for offline display; board transport + in-app simulator; Board debug screen.
2. Firmware: sensor scan + LEDs + BLE protocol in MicroPython; check scan rate with LEDs pulsing.
3. App: `GameView` + sync engine, tested through over-the-board play; then seek + resume, then puzzles.
4. Firmware OTA loader and update flow.
5. Mechanical: per-intersection insert pattern, control pod; print-test the frame/border joint.

## Open questions

- Insert pattern per 2×4 tile (~5 screws; shared corners vs screws inside each tile).
- How far the tile PCBs extend past the outer square lines (border bosses assume ≤ 2.5 mm, `pcb_ext`).
- Rim height (what goes underneath; `rim_h` = 15 mm for now), control pod side, print bed size (plates assume 256 mm).
- Captures red or yellow. Whether the old `shim.scad` is still needed.
- To test on the phone: Bluefy offline loading, screen wake lock, sign-in in Bluefy, whether lichess.org links
  open the Lichess app.
