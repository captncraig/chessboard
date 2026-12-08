import { href } from '../router'

// Static for now: board and Lichess status get wired up in later increments.
const boardConnected = false
const signedIn = false

export function Home() {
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
        <div className="status-row">
          <span className={`dot ${signedIn ? 'on' : ''}`} />
          <span className="status-text">Lichess: not signed in</span>
          <button className="btn small" disabled>
            Sign in
          </button>
        </div>
      </section>

      <nav className="actions">
        <ActionButton route="seek" label="Seek game" note="Sign in to Lichess first" disabled={!signedIn} />
        <ActionButton route="otb" label="Over the board" note="Coming soon" disabled />
        <ActionButton route="puzzles" label="Puzzles" note="Coming soon" disabled />
      </nav>
    </div>
  )
}

function ActionButton(props: { route: 'seek' | 'otb' | 'puzzles'; label: string; note: string; disabled: boolean }) {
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
    </a>
  )
}
