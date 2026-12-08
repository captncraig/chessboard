import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react'
import { LICHESS, clearToken, getToken, handleRedirect, signOut as revoke, startLogin } from './auth'

export type Account = {
  username: string
  title?: string
  rapid?: number
}

export type LichessState =
  | { status: 'loading' }
  | { status: 'signedOut'; error?: string }
  | { status: 'signedIn'; account: Account; token: string }

type LichessContext = LichessState & {
  signIn: () => void
  signOut: () => void
}

const Ctx = createContext<LichessContext | null>(null)

async function fetchAccount(token: string): Promise<Account> {
  const res = await fetch(`${LICHESS}/api/account`, { headers: { Authorization: `Bearer ${token}` } })
  if (res.status === 401) throw Object.assign(new Error('Your Lichess sign-in expired.'), { expired: true })
  if (!res.ok) throw new Error(`Couldn't load your Lichess account (HTTP ${res.status}).`)
  const a = await res.json()
  return { username: a.username, title: a.title, rapid: a.perfs?.rapid?.rating }
}

export function LichessProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<LichessState>({ status: 'loading' })

  useEffect(() => {
    let cancelled = false
    ;(async () => {
      try {
        await handleRedirect()
        const token = getToken()
        if (!token) return !cancelled && setState({ status: 'signedOut' })
        const account = await fetchAccount(token)
        if (!cancelled) setState({ status: 'signedIn', account, token })
      } catch (e) {
        if ((e as { expired?: boolean }).expired) clearToken()
        if (!cancelled) setState({ status: 'signedOut', error: (e as Error).message })
      }
    })()
    return () => {
      cancelled = true
    }
  }, [])

  const signIn = useCallback(() => {
    startLogin().catch((e: Error) => setState({ status: 'signedOut', error: e.message }))
  }, [])

  const signOut = useCallback(() => {
    setState({ status: 'signedOut' })
    void revoke()
  }, [])

  return <Ctx.Provider value={{ ...state, signIn, signOut }}>{children}</Ctx.Provider>
}

export function useLichess(): LichessContext {
  const ctx = useContext(Ctx)
  if (!ctx) throw new Error('useLichess must be used inside <LichessProvider>')
  return ctx
}
