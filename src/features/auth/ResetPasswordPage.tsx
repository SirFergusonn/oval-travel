import { useState, type FormEvent } from 'react'
import { Field } from '../../components/ui/Field'
import { Button } from '../../components/ui/Button'
import { authService } from './auth.service'

export function ResetPasswordPage({
  authorized,
  onComplete,
}: {
  authorized: boolean
  onComplete: () => void
}) {
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!authorized || busy) return
    setError('')

    if (password.length < 12 || password !== confirm) {
      setError('Verifica la longitud y confirmación de la contraseña.')
      return
    }

    setBusy(true)
    try {
      await authService.updatePassword(password)
      await authService.logout()
      onComplete()
    } catch {
      setError('No fue posible completar el proceso. Solicita un nuevo enlace o vuelve a iniciar sesión.')
    } finally {
      setBusy(false)
    }
  }

  return (
    <main className="min-h-dvh grid place-items-center p-5">
      <section className="ot-card w-full max-w-md">
        <div className="ot-kicker mb-2">Oval Mobility</div>
        <h1 className="mb-4">Nueva contraseña</h1>

        {!authorized ? (
          <div className="flex flex-col gap-4">
            <p className="ot-muted">
              El enlace no está disponible o ha expirado.
              Solicita uno nuevo desde el inicio de sesión.
            </p>
            <Button onClick={onComplete}>Volver</Button>
          </div>
        ) : (
          <form onSubmit={submit} className="flex flex-col gap-4">
            <Field label="Nueva contraseña" type="password"
              value={password} minLength={12} required
              autoComplete="new-password"
              onChange={e => setPassword(e.target.value)} />
            <Field label="Confirmar contraseña" type="password"
              value={confirm} minLength={12} required
              autoComplete="new-password"
              onChange={e => setConfirm(e.target.value)} />
            {error && <div className="ot-error" role="alert">{error}</div>}
            <Button type="submit" variant="primary" loading={busy}>
              Actualizar contraseña
            </Button>
          </form>
        )}
      </section>
    </main>
  )
}
