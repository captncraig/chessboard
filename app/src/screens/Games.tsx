import { LICHESS } from '../lichess/auth'
import { useLichess } from '../lichess/account'
import { useActiveGames, type ActiveGame } from '../lichess/games'

export function Games() {
  const lichess = useLichess()
  const games = useActiveGames(15_000)

  if (lichess.status !== 'signedIn') {
    return <p className="placeholder">Sign in to Lichess to see your games.</p>
  }

  return (
    <div className="games">
      <div className="games-head">
        <span className="muted">
          {games.status === 'loaded' ? countText(games.games) : games.status === 'error' ? '' : 'Loading…'}
        </span>
        <button className="btn small" onClick={() => void games.reload()}>
          Refresh
        </button>
      </div>
      {games.status === 'error' && <p className="status-error">{games.error}</p>}
      {games.status === 'loaded' && games.games.length === 0 && (
        <p className="placeholder">No games in progress.</p>
      )}
      {games.status === 'loaded' && (
        <ul className="game-list">
          {sortGames(games.games).map((g) => (
            <GameRow key={g.gameId} game={g} />
          ))}
        </ul>
      )}
      <p className="games-note">Continuing a game on the board comes with the game screen. For now, tapping a game opens it on Lichess.</p>
    </div>
  )
}

function GameRow({ game: g }: { game: ActiveGame }) {
  return (
    <li>
      <a className="game-row" href={`${LICHESS}/${g.gameId}`} target="_blank" rel="noreferrer">
        <span className={`piece-dot ${g.color}`} aria-label={`You play ${g.color}`} />
        <span className="game-main">
          <span className="strong">
            {g.opponent.username}
            {g.opponent.rating !== undefined && <span className="muted"> ({g.opponent.rating})</span>}
          </span>
          <span className="game-meta">
            {cap(g.speed)}
            {g.variant !== 'Standard' && ` · ${g.variant}`}
            {g.rated ? ' · rated' : ' · casual'}
            {g.secondsLeft !== undefined && g.speed !== 'correspondence' && ` · ${clock(g.secondsLeft)} left`}
          </span>
        </span>
        <span className={`turn ${g.isMyTurn ? 'mine' : ''}`}>{g.isMyTurn ? 'Your move' : 'Waiting'}</span>
      </a>
    </li>
  )
}

/** Real-time games first, then your-move before waiting. */
function sortGames(games: ActiveGame[]): ActiveGame[] {
  const rank = (g: ActiveGame) => (g.speed === 'correspondence' ? 2 : 0) + (g.isMyTurn ? 0 : 1)
  return [...games].sort((a, b) => rank(a) - rank(b))
}

export function countText(games: ActiveGame[]): string {
  if (games.length === 0) return 'No games in progress'
  const mine = games.filter((g) => g.isMyTurn).length
  const n = games.length === 1 ? '1 game' : `${games.length} games`
  return mine ? `${n} · your move in ${mine}` : n
}

function cap(s: string) {
  return s.charAt(0).toUpperCase() + s.slice(1)
}

function clock(sec: number): string {
  if (sec >= 86400) return `${Math.floor(sec / 86400)}d`
  if (sec >= 3600) return `${Math.floor(sec / 3600)}h ${Math.floor((sec % 3600) / 60)}m`
  return `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`
}
