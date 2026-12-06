import type { Database } from '../../types/database.types'

export type UserRole = Database['public']['Enums']['rol_usuario']

export type CorporateUser =
  Database['public']['Functions']['mi_sesion']['Returns'][number]

export const ROLE_LABELS: Record<UserRole, string> = {
  consultor: 'Consultor',
  gestor: 'Gestor de viajes',
  administrador: 'Administrador',
}
