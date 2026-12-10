import { useCallback, useEffect, useState } from 'react'
import { LICHESS } from './auth'
import { useLichess } from './account'

// Games the signed-in account is playing right now (GET /api/account/playing).
export type ActiveGame = {
  gameId: string
  color: 'white' | 'black'
  isMyTurn: boolean
  opponent: { username: string; rating?: number; ai?: number }
  speed: string // bullet | blitz | rapid | classical | correspondence
  variant: string
  rated: boolean
  secondsLeft?: number
  lastMove?: string
}

export type ActiveGamesState =
  | { status: 'idle' | 'loading' }
  | { status: 'loaded'; games: ActiveGame[] }
  | { status: 'error'; error: string }

async function fetchPlaying(token: string): Promise<ActiveGame[]> {
  const res = await fetch(`${LICHESS}/api/account/playing?nb=50`, { headers: { Authorization: `Bearer ${token}` } })
  if (!res.ok) throw new Error(`Couldn't load your games (HTTP ${res.status}).`)
  const body = await res.json()
  type Raw = {
    gameId: string
    color: 'white' | 'black'
    isMyTurn: boolean
    opponent?: { username?: string; rating?: number; ai?: number }
    speed: string
    variant?: { name?: string }
    rated: boolean
    secondsLeft?: number
    lastMove?: string
  }
  return (body.nowPlaying as Raw[]).map((g) => ({
    gameId: g.gameId,
    color: g.color,
    isMyTurn: g.isMyTurn,
    opponent: {
      username: g.opponent?.ai ? `Stockfish level ${g.opponent.ai}` : (g.opponent?.username ?? 'Anonymous'),
      rating: g.opponent?.rating,
      ai: g.opponent?.ai,
    },
    speed: g.speed,
    variant: g.variant?.name ?? 'Standard',
    rated: g.rated,
    secondsLeft: g.secondsLeft,
    lastMove: g.lastMove,
  }))
}

/** Active games for the signed-in account. refreshMs > 0 polls while mounted. */
export function useActiveGames(refreshMs = 0) {
  const lichess = useLichess()
  const token = lichess.status === 'signedIn' ? lichess.token : null
  const [state, setState] = useState<ActiveGamesState>({ status: 'idle' })

  const load = useCallback(async () => {
    if (!token) return setState({ status: 'idle' })
    setState((s) => (s.status === 'loaded' ? s : { status: 'loading' }))
    try {
      setState({ status: 'loaded', games: await fetchPlaying(token) })
    } catch (e) {
      setState({ status: 'error', error: (e as Error).message })
    }
  }, [token])

  useEffect(() => {
    void load()
    if (!token || refreshMs <= 0) return
    const id = setInterval(() => void load(), refreshMs)
    return () => clearInterval(id)
  }, [load, token, refreshMs])

  return { ...state, reload: load }
}
