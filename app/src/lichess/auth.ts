// Lichess OAuth2 authorization-code flow with PKCE (S256).
// No client secret and no app registration: client_id is just a name we choose.

export const LICHESS = 'https://lichess.org'
const CLIENT_ID = 'captncraig-chessboard'
const SCOPES = ['board:play', 'puzzle:read', 'puzzle:write', 'challenge:read', 'challenge:write']

const TOKEN_KEY = 'lichess.token'
const PENDING_KEY = 'lichess.pending' // { verifier, state } while away at lichess.org

/** The URL Lichess sends us back to: this page, without query or hash. */
function redirectUri(): string {
  return window.location.origin + window.location.pathname
}

function base64url(bytes: Uint8Array): string {
  let s = ''
  for (const b of bytes) s += String.fromCharCode(b)
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')
}

function randomString(): string {
  return base64url(crypto.getRandomValues(new Uint8Array(32)))
}

async function sha256(text: string): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)))
}

export function getToken(): string | null {
  return localStorage.getItem(TOKEN_KEY)
}

export function clearToken(): void {
  localStorage.removeItem(TOKEN_KEY)
}

/** Navigate to Lichess to ask for permission. Does not return. */
export async function startLogin(): Promise<void> {
  if (!crypto.subtle) {
    // crypto.subtle only exists in secure contexts (https or localhost).
    throw new Error('Sign-in needs HTTPS (or localhost).')
  }
  const verifier = randomString()
  const state = randomString()
  localStorage.setItem(PENDING_KEY, JSON.stringify({ verifier, state }))

  const url = new URL('/oauth', LICHESS)
  url.search = new URLSearchParams({
    response_type: 'code',
    client_id: CLIENT_ID,
    redirect_uri: redirectUri(),
    code_challenge_method: 'S256',
    code_challenge: base64url(await sha256(verifier)),
    scope: SCOPES.join(' '),
    state,
  }).toString()
  window.location.assign(url.toString())
}

let redirectResult: Promise<void> | null = null

/**
 * If this page load is the return from Lichess (?code=… or ?error=…),
 * exchange the code for a token, then strip the query from the address.
 * Safe to call more than once: the work only happens the first time.
 */
export function handleRedirect(): Promise<void> {
  redirectResult ??= doHandleRedirect()
  return redirectResult
}

async function doHandleRedirect(): Promise<void> {
  const params = new URLSearchParams(window.location.search)
  const code = params.get('code')
  const error = params.get('error')
  if (!code && !error) return

  // Remove ?code=…&state=… but keep the #/route.
  window.history.replaceState(null, '', redirectUri() + window.location.hash)

  const pending = JSON.parse(localStorage.getItem(PENDING_KEY) ?? 'null') as
    | { verifier: string; state: string }
    | null
  localStorage.removeItem(PENDING_KEY)

  if (error) {
    if (error === 'access_denied') return // user pressed Cancel; not an error worth showing
    throw new Error(params.get('error_description') ?? error)
  }
  if (!pending || params.get('state') !== pending.state) {
    throw new Error('Sign-in response did not match the request. Please try again.')
  }

  const res = await fetch(`${LICHESS}/api/token`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'authorization_code',
      code: code!,
      code_verifier: pending.verifier,
      redirect_uri: redirectUri(),
      client_id: CLIENT_ID,
    }),
  })
  if (!res.ok) throw new Error(`Lichess refused the sign-in (HTTP ${res.status}).`)
  const body = (await res.json()) as { access_token?: string }
  if (!body.access_token) throw new Error('Lichess did not return a token.')
  localStorage.setItem(TOKEN_KEY, body.access_token)
}

/** Revoke the token on Lichess (best effort) and forget it locally. */
export async function signOut(): Promise<void> {
  const token = getToken()
  clearToken()
  if (!token) return
  try {
    await fetch(`${LICHESS}/api/token`, { method: 'DELETE', headers: { Authorization: `Bearer ${token}` } })
  } catch {
    // Offline or already revoked: the local token is gone either way.
  }
}
