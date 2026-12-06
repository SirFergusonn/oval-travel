import { LoaderCircle } from 'lucide-react'

export function LoadingScreen() {
  return (
    <div className="min-h-dvh flex flex-col items-center justify-center gap-3"
      role="status">
      <LoaderCircle
        className="animate-spin"
        size={28}
        style={{ color: 'var(--accent)' }}
      />
      <span className="ot-muted">Cargando Oval Mobility…</span>
    </div>
  )
}
