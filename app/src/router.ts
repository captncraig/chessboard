import { useEffect, useState } from 'react'

// Hash-based routing: static hosts serve index.html for "/" only, so deep
// links like "/board" would 404 on reload. "#/board" always works.

export type Route = 'home' | 'board' | 'games' | 'seek' | 'otb' | 'puzzles' | 'settings'

const ROUTES: Route[] = ['home', 'board', 'games', 'seek', 'otb', 'puzzles', 'settings']

function parse(hash: string): Route {
  const name = hash.replace(/^#\/?/, '').split(/[/?]/)[0]
  return (ROUTES as string[]).includes(name) ? (name as Route) : 'home'
}

export function href(route: Route): string {
  return route === 'home' ? '#/' : `#/${route}`
}

export function useRoute(): Route {
  const [route, setRoute] = useState(() => parse(window.location.hash))
  useEffect(() => {
    const onChange = () => setRoute(parse(window.location.hash))
    window.addEventListener('hashchange', onChange)
    return () => window.removeEventListener('hashchange', onChange)
  }, [])
  return route
}
