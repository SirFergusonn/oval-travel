import { useState, type FormEvent } from 'react'
import { Eye, EyeOff } from 'lucide-react'
import { Brand } from '../../components/shared/Brand'
import { ThemeToggle } from '../../components/shared/ThemeToggle'
import { Button } from '../../components/ui/Button'
import { Field } from '../../components/ui/Field'
import { authService } from './auth.service'

type Mode = 'login' | 'register' | 'recover'

const CONTENT = {
  login: {
    title: 'Bienvenido a Oval Mobility',
    description: 'Ingresa con tu cuenta corporativa.',
    action: 'Iniciar sesión',
  },
  register: {
    title: 'Crear cuenta',
    description: 'Regístrate con tu correo corporativo autorizado.',
    action: 'Crear cuenta',
  },
  recover: {
    title: 'Recuperar contraseña',
    description: 'Solicita un enlace de recuperación.',
    action: 'Enviar enlace',
  },
}

export function AuthPage() {
  const [mode, setMode] = useState<Mode>('login')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [visible, setVisible] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [message, setMessage] = useState('')

  function changeMode(next: Mode) {
    setMode(next)
    setError('')
    setMessage('')
    setPassword('')
    setConfirm('')
    setVisible(false)
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (busy) return
    setError('')
    setMessage('')

    if (mode === 'register' && password !== confirm) {
      setError('Las contraseñas no coinciden.')
      return
    }

    setBusy(true)

    try {
      if (mode === 'login') {
        await authService.login(email, password)
      } else if (mode === 'register') {
        await authService.register(email, password)
        setMessage('Revisa tu correo para completar la verificación de la cuenta.')
        setPassword('')
        setConfirm('')
      } else {
        await authService.recover(email)
        setMessage('Si la cuenta está registrada, recibirás un enlace de recuperación.')
      }
    } catch {
      setError(
        mode === 'login'
          ? 'No fue posible iniciar sesión. Verifica tus datos y la confirmación del correo.'
          : 'No fue posible completar la solicitud. Intenta nuevamente o contacta al administrador.'
      )
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="min-h-dvh flex flex-col">
      <header className="bg-[#113468] text-white flex items-center justify-between px-5 py-3">
        <Brand />
        <ThemeToggle />
      </header>

      <main className="flex-1 grid place-items-center p-5 sm:p-10">
        <section className="ot-card w-full max-w-[430px] !p-6 sm:!p-9">
          <div className="ot-kicker mb-3">Oval Consultoría</div>
          <h1 className="!text-[26px] mb-2">{CONTENT[mode].title}</h1>
          <p className="ot-muted mb-7">{CONTENT[mode].description}</p>

          <form onSubmit={submit} className="flex flex-col gap-4">
            <Field
              label="Correo corporativo"
              type="email"
              value={email}
              onChange={e => setEmail(e.target.value)}
              placeholder="nombre@empresa.com"
              autoComplete="email"
              required
              disabled={busy}
            />

            {mode !== 'recover' && (
              <>
                <div className="relative">
                  <Field
                    label="Contraseña"
                    type={visible ? 'text' : 'password'}
                    value={password}
                    onChange={e => setPassword(e.target.value)}
                    autoComplete={mode === 'login' ? 'current-password' : 'new-password'}
                    minLength={mode === 'register' ? 12 : undefined}
                    required
                    disabled={busy}
                    style={{ paddingRight: 44 }}
                  />
                  <button
                    type="button"
                    className="absolute right-3 bottom-3 ot-muted"
                    onClick={() => setVisible(!visible)}
                    aria-label={visible ? 'Ocultar contraseña' : 'Mostrar contraseña'}
                  >
                    {visible ? <EyeOff size={17} /> : <Eye size={17} />}
                  </button>
                </div>

                {mode === 'register' && (
                  <>
                    <Field
                      label="Confirmar contraseña"
                      type="password"
                      value={confirm}
                      onChange={e => setConfirm(e.target.value)}
                      autoComplete="new-password"
                      minLength={12}
                      required
                      disabled={busy}
                    />
                    <p className="ot-muted text-xs">
                      Utiliza al menos 12 caracteres.
                    </p>
                  </>
                )}
              </>
            )}

            {mode === 'login' && (
              <button
                type="button"
                className="ot-link text-right text-xs"
                disabled={busy}
                onClick={() => changeMode('recover')}
              >
                ¿Olvidaste tu contraseña?
              </button>
            )}

            {error && <div className="ot-error" role="alert">{error}</div>}
            {message && <div className="ot-success" role="status">{message}</div>}

            <Button type="submit" variant="primary" loading={busy}>
              {CONTENT[mode].action}
            </Button>
          </form>

          <div className="mt-6 pt-5 text-center border-t"
            style={{ borderColor: 'var(--line-soft)' }}>
            {mode === 'login' ? (
              <p className="ot-muted text-sm">
                ¿Primera vez?{' '}
                <button className="ot-link" disabled={busy}
                  onClick={() => changeMode('register')}>
                  Crear cuenta
                </button>
              </p>
            ) : (
              <button className="ot-link" disabled={busy}
                onClick={() => changeMode('login')}>
                Volver al inicio de sesión
              </button>
            )}
          </div>
        </section>
      </main>

      <footer className="text-center ot-muted text-xs p-5">
        Oval Consultoría · Plataforma de uso corporativo
      </footer>
    </div>
  )
}
