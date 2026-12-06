import {
  LayoutDashboard, PlusCircle, Plane, UserRound,
  Inbox, CalendarDays, ChartNoAxesColumn, Users,
  FileSpreadsheet, ShieldCheck, Bell,
} from 'lucide-react'
import type { UserRole } from '../features/auth/auth.types'

export const personalNavigation = [
  { label: 'Inicio', path: '/', icon: LayoutDashboard },
  { label: 'Nueva solicitud', path: '/solicitudes/nueva', icon: PlusCircle },
  { label: 'Mis viajes', path: '/viajes', icon: Plane },
  { label: 'Mi perfil', path: '/perfil', icon: UserRound },
  { label: 'Notificaciones', path: '/notificaciones', icon: Bell },
]

export const managementNavigation = [
  { label: 'Bandeja de gestión', path: '/gestion', icon: Inbox },
  { label: 'Calendario', path: '/calendario', icon: CalendarDays },
  { label: 'Proyectos y costos', path: '/costos', icon: ChartNoAxesColumn },
  { label: 'Colaboradores', path: '/colaboradores', icon: Users },
]

export const adminNavigation = [
  { label: 'Importaciones', path: '/importaciones', icon: FileSpreadsheet },
  { label: 'Usuarios y roles', path: '/usuarios', icon: ShieldCheck },
]

export function canManage(role: UserRole) {
  return role === 'gestor' || role === 'administrador'
}


export function mobileNavigation(role: UserRole) {
  return canManage(role)
    ? [
        personalNavigation[0],
        managementNavigation[0],
        personalNavigation[1],
        personalNavigation[2],
      ]
    : personalNavigation.slice(0, 4)
}
