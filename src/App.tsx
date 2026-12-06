import { lazy, Suspense } from 'react'
import { Routes, Route, Navigate, useLocation, useNavigate } from 'react-router-dom'
import { toast } from 'sonner'
import { useAuth } from './features/auth/useAuth'
import { authService } from './features/auth/auth.service'
import { AuthPage } from './features/auth/AuthPage'
import { ResetPasswordPage } from './features/auth/ResetPasswordPage'
import { AppLayout } from './components/layout/AppLayout'
import { LoadingScreen } from './components/shared/LoadingScreen'
import { Card } from './components/ui/Card'
import { Button } from './components/ui/Button'
import {
  personalNavigation,
  managementNavigation,
  adminNavigation,
  canManage,
} from './config/navigation'

const MaestrosPage = lazy(() => import('./features/administracion/MaestrosPage').then(m => ({ default: m.MaestrosPage })))
const ImportacionesPage = lazy(() => import('./features/administracion/ImportacionesPage').then(m => ({ default: m.ImportacionesPage })))
const CalendarioPage = lazy(() => import('./features/calendario/CalendarioPage').then(m => ({ default: m.CalendarioPage })))
const CostosPage = lazy(() => import('./features/costos/CostosPage').then(m => ({ default: m.CostosPage })))
const GestionDetalle = lazy(() => import('./features/gestion/GestionDetalle').then(m => ({ default: m.GestionDetalle })))
const GestionPage = lazy(() => import('./features/gestion/GestionPage').then(m => ({ default: m.GestionPage })))
const ProfilePage = lazy(() => import('./features/perfil/ProfilePage').then(m => ({ default: m.ProfilePage })))
const Dashboard = lazy(() => import('./features/dashboard/Dashboard').then(m => ({ default: m.Dashboard })))
const NotificationsPage = lazy(() => import('./features/notificaciones/NotificationsPage').then(m => ({ default: m.NotificationsPage })))
const NewRequestPage = lazy(() => import('./features/solicitudes/NewRequestPage').then(m => ({ default: m.NewRequestPage })))
const EditRequestPage = lazy(() => import('./features/solicitudes/EditRequestPage').then(m => ({ default: m.EditRequestPage })))
const MyTripsPage = lazy(() => import('./features/viajes/MyTripsPage').then(m => ({ default: m.MyTripsPage })))
const TripDetailPage = lazy(() => import('./features/viajes/TripDetailPage').then(m => ({ default: m.TripDetailPage })))

function ModulePending({ title }: { title: string }) {
  return (
    <div className="flex flex-col gap-4">
      <div className="ot-kicker">Oval Travel</div>
      <h1>{title}</h1>
      <Card>
        <h3>Módulo en construcción</h3>
        <p className="ot-muted mt-2">
          Esta funcionalidad se habilitará en el siguiente bloque de desarrollo.
        </p>
      </Card>
    </div>
  )
}

function App() {
  const auth = useAuth()
  const location = useLocation()
  const navigate = useNavigate()

  if (auth.loading) return <LoadingScreen />

  if (auth.recovering || location.pathname === '/restablecer') {
    return (
      <ResetPasswordPage
        authorized={Boolean(auth.session && auth.recovering)}
        onComplete={() => {
          auth.finishRecovery()
          navigate('/', { replace: true })
        }}
      />
    )
  }

  if (auth.error || (auth.session && !auth.user)) {
    return (
      <main className="min-h-dvh grid place-items-center p-5">
        <Card className="max-w-md w-full flex flex-col gap-4">
          <div className="ot-kicker">Oval Travel</div>
          <h1>Acceso no disponible</h1>
          <p className="ot-muted">
            No fue posible validar tu cuenta corporativa.
            Comprueba tu conexión o contacta al administrador.
          </p>
          <Button onClick={() => window.location.reload()}>
            Reintentar
          </Button>
          <Button onClick={() => {
            void authService.logout().catch(() => {
              toast.error('No fue posible cerrar la sesión.')
            })
          }}>
            Cerrar sesión
          </Button>
        </Card>
      </main>
    )
  }

  if (!auth.session || !auth.user) return <AuthPage />

  const user = auth.user

  return (
    <AppLayout key={user.usuario_id} user={user}>
      <Suspense fallback={<LoadingScreen />}>
      <Routes>
        <Route path="/" element={<Dashboard user={user} />} />

        <Route
          path="/notificaciones"
          element={<NotificationsPage user={user} />}
        />

        <Route
          path="/solicitudes/nueva"
          element={<NewRequestPage user={user} />}
        />

        <Route
          path="/solicitudes/:id/editar"
          element={<EditRequestPage user={user} />}
        />

        <Route
          path="/viajes"
          element={<MyTripsPage user={user} />}
        />

        <Route
          path="/perfil"
          element={<ProfilePage user={user} />}
        />

        <Route
          path="/viajes/:id"
          element={<TripDetailPage user={user} />}
        />

        {personalNavigation.filter(item =>
          item.path !== '/' &&
          item.path !== '/notificaciones' &&
          item.path !== '/solicitudes/nueva' &&
          item.path !== '/viajes' &&
          item.path !== '/perfil'
        ).map(item => (
          <Route key={item.path} path={item.path}
            element={<ModulePending title={item.label} />} />
        ))}

        <Route
          path="/gestion"
          element={canManage(user.rol)
            ? <GestionPage />
            : <Navigate to="/" replace />}
        />

        <Route
          path="/gestion/:id"
          element={canManage(user.rol)
            ? <GestionDetalle />
            : <Navigate to="/" replace />}
        />

        <Route
          path="/calendario"
          element={canManage(user.rol)
            ? <CalendarioPage />
            : <Navigate to="/" replace />}
        />

        <Route
          path="/costos"
          element={canManage(user.rol)
            ? <CostosPage />
            : <Navigate to="/" replace />}
        />

        {managementNavigation.filter(
          item => !['/gestion', '/calendario', '/costos', '/colaboradores'].includes(item.path)
        ).map(item => (
          <Route key={item.path} path={item.path}
            element={canManage(user.rol)
              ? <ModulePending title={item.label} />
              : <Navigate to="/" replace />} />
        ))}

        <Route
          path="/colaboradores"
          element={canManage(user.rol)
            ? <MaestrosPage />
            : <Navigate to="/" replace />}
        />

        <Route
          path="/usuarios"
          element={user.rol === 'administrador'
            ? <MaestrosPage key="usuarios" usuarios />
            : <Navigate to="/" replace />}
        />

        <Route
          path="/importaciones"
          element={user.rol === 'administrador'
            ? <ImportacionesPage />
            : <Navigate to="/" replace />}
        />

        {adminNavigation.filter(
          item => !['/usuarios', '/importaciones'].includes(item.path)
        ).map(item => (
          <Route key={item.path} path={item.path}
            element={user.rol === 'administrador'
              ? <ModulePending title={item.label} />
              : <Navigate to="/" replace />} />
        ))}

        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
      </Suspense>
    </AppLayout>
  )
}

export default App
