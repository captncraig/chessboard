import { href, useRoute, type Route } from './router'
import { Games } from './screens/Games'
import { Home } from './screens/Home'
import { Placeholder } from './screens/Placeholder'

const TITLES: Record<Route, string> = {
  home: 'Chessboard',
  board: 'Board',
  games: 'Active games',
  seek: 'Seek game',
  otb: 'Over the board',
  puzzles: 'Puzzles',
  settings: 'Settings',
}

export function App() {
  const route = useRoute()

  return (
    <div className="shell">
      <header className="topbar">
        {route !== 'home' ? (
          <a className="back" href={href('home')} aria-label="Back to home">
            ‹
          </a>
        ) : (
          <span className="back" />
        )}
        <h1>{TITLES[route]}</h1>
        <a className="gear" href={href('settings')} aria-label="Settings">
          ⚙
        </a>
      </header>

      <main className="content">
        {route === 'home' ? <Home /> : route === 'games' ? <Games /> : <Placeholder title={TITLES[route]} />}
      </main>
    </div>
  )
}
