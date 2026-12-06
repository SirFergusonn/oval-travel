import type { Json } from '../../types/database.types'
import type { EstadoSolicitud } from '../../services/travel.service'

export type JsonRecord = {
  [key: string]: Json | undefined
}

export function record(value: Json | undefined): JsonRecord {
  if (
    value &&
    typeof value === 'object' &&
    !Array.isArray(value)
  ) {
    return value
  }

  return {}
}

export function records(value: Json | undefined): JsonRecord[] {
  if (!Array.isArray(value)) return []

  return value
    .filter(v =>
      v !== null &&
      typeof v === 'object' &&
      !Array.isArray(v),
    )
    .map(record)
}

export function text(
  value: Json | undefined,
  fallback = '',
): string {
  if (typeof value === 'string') return value || fallback
  if (typeof value === 'number') return String(value)
  return fallback
}

export function estadoValido(
  value: Json | undefined,
): value is EstadoSolicitud {
  return [
    'borrador',
    'pendiente',
    'en_gestion',
    'confirmada',
    'cancelada',
  ].includes(text(value))
}

export function errorMessage(error: unknown): string {
  if (
    error &&
    typeof error === 'object' &&
    'message' in error
  ) {
    return String(error.message)
  }

  return 'No fue posible completar la operación.'
}
