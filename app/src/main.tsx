import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import { App } from './App'
import { LichessProvider } from './lichess/account'
import './styles.css'

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <LichessProvider>
      <App />
    </LichessProvider>
  </StrictMode>,
)
