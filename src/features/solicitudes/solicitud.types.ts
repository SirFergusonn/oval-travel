import { createId } from '../../lib/utils'
import type { TipoItinerario } from '../../services/travel.service'

export type TipoServicio = 'vuelo' | 'hotel' | 'traslado'

export interface Viajero {
  empleado_id: string
  nombre: string
  observaciones: string
}

export interface Asignacion {
  empleado_id: string
  equipaje_mochila?: boolean
  equipaje_10kg?: boolean
  equipaje_15kg?: boolean
  equipaje_23kg?: boolean
  preferencia_asiento?: string
  observaciones: string
}

export interface Servicio {
  id: string
  tipo: TipoServicio
  ciudad_origen: string
  ciudad_destino: string
  pais_origen: string
  pais_destino: string
  aeropuerto_origen: string
  aeropuerto_destino: string
  fecha_inicio: string
  fecha_fin: string
  hora_inicio: string
  hora_fin: string
  zona_horaria_inicio: string
  zona_horaria_fin: string
  franja_horaria_preferida: string
  aerolinea: string
  numero_vuelo: string
  numero_vuelo_sugerido: string
  nombre_hotel: string
  direccion_hotel: string
  tipo_habitacion: string
  cantidad_habitaciones: string
  servicios_hotel: string
  preferencia_hotel: string
  sentido_traslado: string
  direccion_recogida: string
  direccion_destino: string
  tipo_transporte: string
  observaciones: string
  viajeros: Asignacion[]
}

export type ModalidadMovilidad =
  | 'autogestionada'
  | 'conductor'
  | 'mixta'

export interface SolicitudForm {
  modalidad_movilidad?: ModalidadMovilidad | null
  proyecto_id: string
  tipo_itinerario: TipoItinerario
  comentarios: string
  viajeros: Viajero[]
  servicios: Servicio[]
}

export function nuevoServicio(
  tipo: TipoServicio,
  viajeros: Viajero[],
): Servicio {
  return {
    id: createId(),
    tipo,
    ciudad_origen: '',
    ciudad_destino: '',
    pais_origen: 'Colombia',
    pais_destino: 'Colombia',
    aeropuerto_origen: '',
    aeropuerto_destino: '',
    fecha_inicio: '',
    fecha_fin: '',
    hora_inicio: '',
    hora_fin: '',
    zona_horaria_inicio: 'America/Bogota',
    zona_horaria_fin: 'America/Bogota',
    franja_horaria_preferida: '',
    aerolinea: '',
    numero_vuelo: '',
    numero_vuelo_sugerido: '',
    nombre_hotel: '',
    direccion_hotel: '',
    tipo_habitacion: '',
    cantidad_habitaciones: '',
    servicios_hotel: '',
    preferencia_hotel: '',
    sentido_traslado: '',
    direccion_recogida: '',
    direccion_destino: '',
    tipo_transporte: '',
    observaciones: '',
    viajeros: viajeros.map(v => ({
      empleado_id: v.empleado_id,
      observaciones: '',
    })),
  }
}
