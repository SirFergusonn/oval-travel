import { clsx, type ClassValue } from 'clsx'
import { twMerge } from 'tailwind-merge'

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}

export function formatCOP(value: number): string {
  return new Intl.NumberFormat('es-CO', {
    style: 'currency',
    currency: 'COP',
    maximumFractionDigits: 0,
  }).format(value)
}

export function formatDate(value: string | null): string {
  if (!value) return 'Sin definir'

  const date = new Date(
    /^\d{4}-\d{2}-\d{2}$/.test(value)
      ? value + 'T12:00:00-05:00'
      : value
  )

  if (Number.isNaN(date.getTime())) return 'Sin definir'

  return new Intl.DateTimeFormat('es-CO', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    timeZone: 'America/Bogota',
  }).format(date)
}

export function createId(): string {
  return crypto.randomUUID()
}
