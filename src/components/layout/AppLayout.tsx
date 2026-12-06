import { UserAvatar } from '../shared/UserAvatar'
import { useState, type ReactNode } from 'react'
import { NavLink, Link } from 'react-router-dom'
import { Menu, X, LogOut, Bell } from 'lucide-react'
import { useQuery } from '@tanstack/react-query'
import { toast } from 'sonner'
import { Brand } from '../shared/Brand'
import { ThemeToggle } from '../shared/ThemeToggle'
import { authService } from '../../features/auth/auth.service'
import {
  ROLE_LABELS,
  type CorporateUser,
} from '../../features/auth/auth.types'
import {
  personalNavigation,
  managementNavigation,
  adminNavigation,
  canManage,
  mobileNavigation,
} from '../../config/navigation'
import { supabase } from '../../lib/supabase'

export function AppLayout({
  user,
  children,
}: {
  user: CorporateUser
  children: ReactNode
}) {
  const [menuOpen, setMenuOpen] = useState(false)
  const [leaving, setLeaving] = useState(false)

  const unread = useQuery({
    queryKey: ['notifications-count', user.usuario_id],
    queryFn: async () => {
      const { data, error } = await supabase.rpc('contar_notificaciones_no_leidas')
      if (error) throw error
      return data
    },
    refetchInterval: 60_000,
  })

  async function logout() {
    const allowed = window.dispatchEvent(
      new Event('oval-travel:before-logout', {
        cancelable: true,
      }),
    )

    if (!allowed) return

    setLeaving(true)
    try {
      await authService.logout()
    } catch {
      toast.error('No fue posible cerrar la sesión.')
    } finally {
      setLeaving(false)
    }
  }

  const groups = [
    { title: 'Espacio personal', items: personalNavigation },
    ...(canManage(user.rol)
      ? [{ title: 'Gestión de viajes', items: managementNavigation }]
      : []),
    ...(user.rol === 'administrador'
      ? [{ title: 'Administración', items: adminNavigation }]
      : []),
  ]

  return (
    <div className="min-h-dvh">
      <header className="sticky top-0 z-40 h-[56px] bg-[#113468] text-white flex items-center gap-1 px-2 sm:gap-3 sm:px-5">
        <button className="md:hidden min-w-11 min-h-11 flex items-center justify-center rounded-xl" type="button"
          aria-label={menuOpen ? 'Cerrar menú' : 'Abrir menú'}
          aria-expanded={menuOpen}
          aria-controls="oval-navigation"
          onClick={() => setMenuOpen(!menuOpen)}>
          {menuOpen ? <X size={21} /> : <Menu size={21} />}
        </button>

        <Link to="/" onClick={() => setMenuOpen(false)}>
          <Brand />
        </Link>

        <div className="flex-1" />

        <ThemeToggle />

        <Link to="/notificaciones"
          onClick={() => setMenuOpen(false)}
          className="relative min-w-11 min-h-11 flex items-center justify-center rounded-xl"
          aria-label={'Notificaciones' + (
            unread.data ? ': ' + unread.data + ' sin leer' : ''
          )}>
          <Bell size={19} />
          {Boolean(unread.data && unread.data > 0) && (
            <span className="absolute top-0 right-0 bg-[#FBB701] text-[#06162E] text-[10px] font-bold rounded-full px-1.5">
              {unread.data! > 99 ? '99+' : unread.data}
            </span>
          )}
        </Link>

        <Link to="/perfil"
          className="flex w-11 h-11 rounded-full bg-white/15 items-center justify-center font-semibold shrink-0"
          onClick={() => setMenuOpen(false)} aria-label="Mi perfil">
          <UserAvatar
            userId={user.usuario_id}
            name={user.nombre}
            className="w-11 h-11 text-sm"
          />
        </Link>
      </header>

      {menuOpen && (
        <button
          className="fixed inset-0 top-[56px] bg-black/50 z-20 md:hidden"
          aria-label="Cerrar menú"
          onClick={() => setMenuOpen(false)}
        />
      )}

      <aside
        id="oval-navigation"
        className={
          'fixed top-[56px] bottom-0 left-0 w-[250px] z-30 flex flex-col border-r ' +
          (menuOpen ? 'flex' : 'hidden md:flex')
        }
        style={{
          background: 'var(--surface)',
          borderColor: 'var(--line)',
        }}
      >
        <div className="p-4 border-b"
          style={{ borderColor: 'var(--line-soft)' }}>
          <div className="font-semibold truncate">{user.nombre}</div>
          <div className="ot-muted text-xs">{ROLE_LABELS[user.rol]}</div>
        </div>

        <nav className="flex-1 overflow-y-auto p-3" aria-label="Navegación principal">
          {groups.map(group => (
            <section key={group.title} className="mb-5">
              <div className="ot-muted text-[10px] uppercase tracking-[.12em] font-semibold px-2 mb-2">
                {group.title}
              </div>

              {group.items.map(item => (
                <NavLink
                  key={item.path}
                  to={item.path}
                  end={item.path === '/'}
                  onClick={() => setMenuOpen(false)}
                  className="flex items-center gap-3 px-3 py-2.5 rounded-lg mb-1"
                  style={({ isActive }) => ({
                    background: isActive ? 'var(--accent-soft)' : 'transparent',
                    color: isActive ? 'var(--accent)' : 'var(--fg)',
                    fontWeight: isActive ? 600 : 400,
                  })}
                >
                  <item.icon size={17} />
                  {item.label}
                </NavLink>
              ))}
            </section>
          ))}
        </nav>

        <div className="p-3 border-t" style={{ borderColor: 'var(--line-soft)' }}>
          <button
            onClick={logout}
            disabled={leaving}
            className="ot-btn w-full">
            <LogOut size={16} />
            {leaving ? 'Cerrando…' : 'Cerrar sesión'}
          </button>
        </div>
      </aside>

      <main className="md:ml-[250px] min-h-[calc(100dvh-56px)] p-4 sm:p-6 lg:p-8 pb-[calc(96px+env(safe-area-inset-bottom))] md:pb-8"
        style={{ background: 'var(--canvas)' }}>
        <div className="max-w-[1440px] mx-auto">{children}</div>
      </main>

      <nav
        aria-label="Navegación móvil"
        className="ot-mobile-nav fixed bottom-0 left-0 right-0 z-10 md:hidden flex border-t"
        style={{
          background: 'var(--surface)',
          borderColor: 'var(--line)',
          paddingBottom: 'env(safe-area-inset-bottom)',
        }}>
        {mobileNavigation(user.rol).map(item => (
          <NavLink
            key={item.path}
            to={item.path}
            end={item.path === '/'}
            onClick={() => setMenuOpen(false)}
            className="ot-mobile-tab flex-1 min-w-0 flex flex-col items-center justify-center gap-1 py-2"
            style={({ isActive }) => ({
              color: isActive ? 'var(--accent)' : 'var(--muted)',
            })}>
            <span className="ot-mobile-tab-icon"><item.icon size={22} /></span>
            <span className="text-[11px] font-medium text-center leading-tight">
              {item.path === '/solicitudes/nueva' ? 'Solicitar'
                : item.path === '/gestion' ? 'Gestión'
                : item.path === '/viajes' ? 'Viajes'
                : item.path === '/perfil' ? 'Perfil'
                : item.label}
            </span>
          </NavLink>
        ))}
      </nav>
    </div>
  )
}
