import { Component } from 'react'
import type { ReactNode } from 'react'

type Props = {
  children: ReactNode
}

type State = {
  hasError: boolean
}

export class ErrorBoundary extends Component<Props, State> {
  state: State = {
    hasError: false,
  }

  static getDerivedStateFromError(): State {
    return { hasError: true }
  }

  render() {
    if (this.state.hasError) {
      return (
        <main className="min-h-dvh grid place-items-center p-5">
          <section
            className="ot-card max-w-md w-full flex flex-col gap-4"
            role="alert"
          >
            <div className="ot-kicker">Oval Travel</div>
            <h1>No pudimos cargar esta pantalla</h1>
            <p className="ot-muted">
              Intenta recargar la aplicación.
              Si el problema continúa, contacta al administrador.
            </p>
            <button
              type="button"
              className="ot-btn primary"
              onClick={() => window.location.reload()}
            >
              Recargar aplicación
            </button>
          </section>
        </main>
      )
    }

    return this.props.children
  }
}
