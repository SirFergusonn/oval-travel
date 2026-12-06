import type {
  EstadoSolicitud,
  TipoItinerario,
} from '../services/travel.service'

export const ESTADOS_SOLICITUD: Record<
  EstadoSolicitud,
  { label: string; color: string }
> = {
  borrador: {
    label: 'Borrador',
    color: 'slate',
  },
  pendiente: {
    label: 'Pendiente',
    color: 'amber',
  },
  en_gestion: {
    label: 'En gestión',
    color: 'blue',
  },
  confirmada: {
    label: 'Confirmada',
    color: 'emerald',
  },
  cancelada: {
    label: 'Cancelada',
    color: 'red',
  },
}

export const TIPOS_ITINERARIO: {
  value: TipoItinerario
  label: string
  description: string
}[] = [
  {
    value: 'solo_ida',
    label: 'Solo ida',
    description: 'Viaje en un único sentido',
  },
  {
    value: 'ida_vuelta',
    label: 'Ida y vuelta',
    description: 'Salida y regreso',
  },
  {
    value: 'multidestino',
    label: 'Multidestino',
    description: 'Viaje con múltiples trayectos',
  },
]

export const ETAPAS_SOLICITUD = [
  'Datos generales',
  'Vuelos',
  'Alojamiento',
  'Movilidad',
  'Revisión',
] as const

export const EQUIPAJES = [
  {
    key: 'equipaje_mochila',
    label: 'Artículo personal',
    description: 'Mochila o bolso pequeño',
  },
  {
    key: 'equipaje_10kg',
    label: 'Equipaje de 10 kg',
    description: 'Equipaje de cabina',
  },
  {
    key: 'equipaje_15kg',
    label: 'Equipaje de 15 kg',
    description: 'Equipaje facturado',
  },
  {
    key: 'equipaje_23kg',
    label: 'Equipaje de 23 kg',
    description: 'Equipaje facturado',
  },
] as const

export const PREFERENCIAS_ASIENTO = [
  { value: 'ventana', label: 'Ventana' },
  { value: 'pasillo', label: 'Pasillo' },
  { value: 'indiferente', label: 'Sin preferencia' },
] as const
