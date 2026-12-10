import { useLichess } from '../lichess/account'
import { useActiveGames } from '../lichess/games'
import { href } from '../router'
import { countText } from './Games'

// Board status is still static: it gets wired up with the transport layer.
const boardConnected = false

export function Home() {
  const lichess = useLichess()
  const signedIn = lichess.status === 'signedIn'
  const games = useActiveGames()
  const gamesNote = !signedIn
    ? 'Sign in to Lichess first'
    : games.status === 'loaded'
      ? countText(games.games)
      : games.status === 'error'
        ? "Couldn't check"
        : 'Checking…'

  return (
    <div className="home">
      <section className="status">
        <div className="status-row">
          <span className={`dot ${boardConnected ? 'on' : ''}`} />
          <span className="status-text">Board: not connected</span>
          <a className="btn small" href={href('board')}>
            Pair board
          </a>
        </div>
        <LichessRow />
      </section>

      <nav className="actions">
        <ActionButton route="games" label="Active games" note={gamesNote} disabled={!signedIn} />
        <ActionButton route="seek" label="Seek game" note={signedIn ? "" : "Sign in to Lichess first"} disabled={!signedIn} />
        <ActionButton route="otb" label="Over the board" note="Coming soon" disabled />
        <ActionButton route="puzzles" label="Puzzles" note="Coming soon" disabled />
      </nav>
    </div>
  )
}

function LichessRow() {
  const lichess = useLichess()

  if (lichess.status === 'loading') {
    return (
      <div className="status-row">
        <span className="dot pending" />
        <span className="status-text">Lichess: checking…</span>
      </div>
    )
  }

  if (lichess.status === 'signedIn') {
    const { username, title, rapid } = lichess.account
    return (
      <div className="status-row">
        <span className="dot on" />
        <span className="status-text">
          <span className="strong">
            {title && <span className="title">{title} </span>}
            {username}
          </span>
          {rapid !== undefined && <span> · {rapid} rapid</span>}
        </span>
        <button className="btn small" onClick={lichess.signOut}>
          Sign out
        </button>
      </div>
    )
  }

  return (
    <>
      <div className="status-row">
        <span className="dot" />
        <span className="status-text">Lichess: not signed in</span>
        <button className="btn small" onClick={lichess.signIn}>
          Sign in
        </button>
      </div>
      {lichess.error && <p className="status-error">{lichess.error}</p>}
    </>
  )
}

function ActionButton(props: { route: 'games' | 'seek' | 'otb' | 'puzzles'; label: string; note: string; disabled: boolean }) {
  if (props.disabled) {
    return (
      <div className="action disabled" aria-disabled="true">
        <span className="action-label">{props.label}</span>
        <span className="action-note">{props.note}</span>
      </div>
    )
  }
  return (
    <a className="action" href={href(props.route)}>
      <span className="action-label">{props.label}</span>
      {props.note && <span className="action-note">{props.note}</span>}
    </a>
  )
}
