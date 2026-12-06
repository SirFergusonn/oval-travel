import type { Json } from '../../types/database.types'
import {
  record,
  records,
  text,
} from '../viajes/trip-detail'
import {
  nuevoServicio,
} from './solicitud.types'
import type {
  SolicitudForm,
  Servicio,
  Viajero,
  Asignacion,
} from './solicitud.types'

export interface RestoredRequest {
  id: string
  version: number
  estado: 'borrador' | 'pendiente'
  form: SolicitudForm
}

export function restoreRequest(
  data: Json,
): RestoredRequest {
  const d = record(data)

  if (
    d.soy_solicitante !== true ||
    d.puedo_editar !== true ||
    (d.estado !== 'borrador' &&
      d.estado !== 'pendiente') ||
    typeof d.version !== 'number' ||
    typeof d.id !== 'string'
  ) {
    throw new Error(
      'Esta solicitud no se encuentra disponible para edición.',
    )
  }

  const project = record(d.proyecto)

  const travelers: Viajero[] = records(d.viajeros)
    .map(v => ({
      empleado_id: text(v.empleado_id),
      nombre: text(v.nombre),
      observaciones: text(v.observaciones),
    }))

  const assignments = records(d.asignaciones)

  const services: Servicio[] = records(d.servicios)
    .map(s => {
      if (
        s.tipo !== 'vuelo' &&
        s.tipo !== 'hotel' &&
        s.tipo !== 'traslado'
      ) {
        throw new Error('Tipo de servicio desconocido.')
      }

      const service = nuevoServicio(s.tipo, [])

      const fields = Object.keys(service).filter(
        k => k !== 'viajeros' && k !== 'tipo',
      ) as Exclude<keyof Servicio, 'viajeros' | 'tipo'>[]

      for (const field of fields) {
        service[field] = text(s[field])
      }

      if (!service.id) {
        throw new Error('Servicio sin identificador.')
      }

      service.viajeros = assignments
        .filter(a => a.servicio_id === service.id)
        .map((a): Asignacion => ({
          empleado_id: text(a.empleado_id),
          equipaje_mochila:
            typeof a.equipaje_mochila === 'boolean'
              ? a.equipaje_mochila : undefined,
          equipaje_10kg:
            typeof a.equipaje_10kg === 'boolean'
              ? a.equipaje_10kg : undefined,
          equipaje_15kg:
            typeof a.equipaje_15kg === 'boolean'
              ? a.equipaje_15kg : undefined,
          equipaje_23kg:
            typeof a.equipaje_23kg === 'boolean'
              ? a.equipaje_23kg : undefined,
          preferencia_asiento:
            text(a.preferencia_asiento) || undefined,
          observaciones: text(a.observaciones),
        }))

      return service
    })

  const tipo = d.tipo_itinerario

  if (
    tipo !== 'solo_ida' &&
    tipo !== 'ida_vuelta' &&
    tipo !== 'multidestino' &&
    tipo !== null
  ) {
    throw new Error('Tipo de itinerario desconocido.')
  }

  return {
    id: d.id,
    version: d.version,
    estado: d.estado,
    form: {
      proyecto_id: text(project.id),
      tipo_itinerario: tipo ?? 'solo_ida',
      comentarios: text(d.comentarios),
      modalidad_movilidad:
        d.modalidad_movilidad === 'autogestionada' ||
        d.modalidad_movilidad === 'conductor' ||
        d.modalidad_movilidad === 'mixta'
          ? d.modalidad_movilidad
          : services.some(s =>
              s.tipo === 'traslado' &&
              s.tipo_transporte === 'transporte_autorizado'
            )
            ? 'conductor'
            : null,
      viajeros: travelers,
      servicios: services,
    },
  }
}
