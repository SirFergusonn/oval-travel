import { createId } from '../../lib/utils'
import { nuevoServicio } from './solicitud.types'
import type { SolicitudForm, Servicio } from './solicitud.types'
import { suggestedRooms } from './room-rules'

export function prepareFlights(
  form: SolicitudForm,
  tipo: SolicitudForm['tipo_itinerario'],
): SolicitudForm {
  const flights = form.servicios.filter(
    s => s.tipo === 'vuelo',
  )

  const others = form.servicios.filter(
    s => s.tipo !== 'vuelo',
  )

  const minimum = tipo === 'solo_ida' ? 1 : 2

  while (flights.length < minimum) {
    const previous = flights.at(-1)
    const next = nuevoServicio('vuelo', form.viajeros)

    if (previous) {
      next.ciudad_origen = previous.ciudad_destino
      next.pais_origen = previous.pais_destino
    }

    flights.push(next)
  }

  if (tipo === 'ida_vuelta' && flights.length === 2) {
    const [outbound, inbound] = flights

    flights[1] = {
      ...inbound,
      ciudad_origen: outbound.ciudad_destino,
      ciudad_destino: outbound.ciudad_origen,
      pais_origen: outbound.pais_destino,
      pais_destino: outbound.pais_origen,
    }
  }

  return {
    ...form,
    tipo_itinerario: tipo,
    servicios: [...flights, ...others],
  }
}

export function validateStep(
  form: SolicitudForm,
  step: number,
): string {
  if (step === 0) {
    if (!form.proyecto_id)
      return 'Selecciona el proyecto asociado al viaje.'

    if (!form.viajeros.length)
      return 'Agrega al menos un viajero.'

    return ''
  }

  const flights = form.servicios.filter(
    s => s.tipo === 'vuelo',
  )

  if (step === 1) {
    for (const [i, flight] of flights.entries()) {
      const name = `vuelo ${i + 1}`

      if (
        !flight.ciudad_origen.trim() ||
        !flight.ciudad_destino.trim()
      ) {
        return `Completa el origen y destino del ${name}.`
      }

      if (
        flight.ciudad_origen.trim().toLowerCase() ===
        flight.ciudad_destino.trim().toLowerCase() &&
        flight.pais_origen === flight.pais_destino
      ) {
        return `El origen y destino del ${name} deben ser diferentes.`
      }

      if (!flight.fecha_inicio)
        return `Selecciona la fecha del ${name}.`

      if (!flight.viajeros.length)
        return `Asigna viajeros al ${name}.`
    }

    for (const traveler of form.viajeros) {
      const assigned = flights.filter(f =>
        f.viajeros.some(a =>
          a.empleado_id === traveler.empleado_id,
        ),
      )

      const minimum =
        form.tipo_itinerario === 'ida_vuelta' ? 2 : 1

      if (assigned.length < minimum) {
        return `${traveler.nombre} necesita al menos ${minimum} vuelo(s).`
      }

      if (
        form.tipo_itinerario === 'solo_ida' &&
        assigned.length !== 1
      ) {
        return `Revisa los vuelos de ${traveler.nombre}.`
      }

      if (form.tipo_itinerario === 'ida_vuelta') {
        const validReturn = assigned.some(outbound =>
          assigned.some(inbound =>
            outbound.id !== inbound.id &&
            outbound.ciudad_origen.trim().toLowerCase() ===
              inbound.ciudad_destino.trim().toLowerCase() &&
            outbound.ciudad_destino.trim().toLowerCase() ===
              inbound.ciudad_origen.trim().toLowerCase() &&
            outbound.pais_origen === inbound.pais_destino &&
            outbound.pais_destino === inbound.pais_origen &&
            outbound.fecha_inicio <= inbound.fecha_inicio,
          ),
        )

        if (!validReturn) {
          return `Revisa la ida y el regreso de ${traveler.nombre}.`
        }
      }
    }
  }

  if (step === 2) {
    const hotels = form.servicios.filter(
      s => s.tipo === 'hotel',
    )

    for (const [i, hotel] of hotels.entries()) {
      const name = `alojamiento ${i + 1}`

      if (!hotel.ciudad_destino.trim())
        return `Selecciona la ciudad del ${name}.`

      if (!hotel.fecha_inicio || !hotel.fecha_fin)
        return `Completa las fechas del ${name}.`

      if (hotel.fecha_fin <= hotel.fecha_inicio)
        return `La salida del ${name} debe ser posterior a la entrada.`

      if (!hotel.tipo_habitacion)
        return `Selecciona el tipo de habitación del ${name}.`

      if (
        !Number.isInteger(Number(hotel.cantidad_habitaciones)) ||
        Number(hotel.cantidad_habitaciones) < 1
      ) {
        return `Indica una cantidad válida de habitaciones para el ${name}.`
      }

      if (!hotel.viajeros.length)
        return `Asigna viajeros al ${name}.`
    }
  }

  if (step === 3) {
    if (!form.modalidad_movilidad)
      return 'Selecciona cómo te desplazarás.'

    const drivers = form.servicios.filter(s =>
      s.tipo === 'traslado' &&
      s.tipo_transporte === 'transporte_autorizado'
    )

    if (
      form.modalidad_movilidad !== 'autogestionada' &&
      drivers.length === 0
    ) {
      return 'Agrega al menos un traslado con conductor.'
    }

    if (
      form.modalidad_movilidad === 'autogestionada' &&
      form.servicios.some(s => s.tipo === 'traslado')
    ) {
      return 'Revisa los traslados registrados.'
    }

    const transfers = form.servicios.filter(
      s => s.tipo === 'traslado',
    )

    for (const [i, transfer] of transfers.entries()) {
      const name = `traslado ${i + 1}`

      if (
        !transfer.ciudad_origen.trim() ||
        !transfer.ciudad_destino.trim()
      ) {
        return `Completa las ciudades del ${name}.`
      }

      if (!transfer.sentido_traslado || !transfer.tipo_transporte)
        return `Selecciona el sentido y transporte del ${name}.`

      if (!transfer.fecha_inicio || !transfer.hora_inicio)
        return `Completa la fecha y hora del ${name}.`

      if (
        !transfer.direccion_recogida.trim() ||
        !transfer.direccion_destino.trim()
      ) {
        return `Completa los puntos de recogida y destino del ${name}.`
      }

      if (!transfer.viajeros.length)
        return `Asigna viajeros al ${name}.`
    }
  }

  return ''
}

export function applyServiceUpdate(f: SolicitudForm, value: Servicio): SolicitudForm {
  const services = f.servicios.map(
    item => item.id === value.id ? value : item,
  )

  if (
    value.tipo === 'vuelo' &&
    f.tipo_itinerario === 'ida_vuelta'
  ) {
    const flights = services.filter(
      item => item.tipo === 'vuelo',
    )

    if (flights.length === 2) {
      const [outbound, inbound] = flights

      return {
        ...f,
        servicios: services.map(item =>
          item.id === inbound.id
            ? {
                ...item,
                ciudad_origen: outbound.ciudad_destino,
                ciudad_destino: outbound.ciudad_origen,
                pais_origen: outbound.pais_destino,
                pais_destino: outbound.pais_origen,
              }
            : item,
        ),
      }
    }
  }

  return { ...f, servicios: services }
}

export function splitServiceByTraveler(f: SolicitudForm, serviceId: string, travelerId: string): SolicitudForm {
  const source = f.servicios.find(
    item => item.id === serviceId,
  )

  if (!source || source.viajeros.length < 2)
    return f

  const assignment = source.viajeros.find(
    item => item.empleado_id === travelerId,
  )

  if (!assignment) return f

  const remaining = source.viajeros.filter(
    item => item.empleado_id !== travelerId,
  )

  const variant = {
    ...source,
    id: createId(),
    viajeros: [{ ...assignment }],
  }

  const originalService = {
    ...source,
    viajeros: remaining,
  }

  if (source.tipo === 'hotel') {
    variant.cantidad_habitaciones = '1'
    originalService.cantidad_habitaciones = String(
      suggestedRooms(source.tipo_habitacion, remaining.length),
    )
  }

  return {
    ...f,
    servicios: f.servicios.flatMap(item =>
      item.id === serviceId
        ? [originalService, variant]
        : [item],
    ),
  }
}

export function mergeEquivalentFlights(f: SolicitudForm): SolicitudForm {
  const flights = f.servicios.filter(
    item => item.tipo === 'vuelo',
  )
  const others = f.servicios.filter(
    item => item.tipo !== 'vuelo',
  )

  const grouped: typeof flights = []

  for (const flight of flights) {
    const { id, viajeros, ...details } = flight
    const signature = JSON.stringify(details)

    const existing = grouped.find(item => {
      const {
        id: existingId,
        viajeros: existingTravelers,
        ...existingDetails
      } = item

      return existingId !== id &&
        existingTravelers.every(a =>
          !viajeros.some(b =>
            a.empleado_id === b.empleado_id,
          ),
        ) &&
        JSON.stringify(existingDetails) === signature
    })

    if (existing && flight.fecha_inicio) {
      existing.viajeros = [
        ...existing.viajeros,
        ...viajeros,
      ]
    } else {
      grouped.push({
        ...flight,
        viajeros: [...viajeros],
      })
    }
  }

  return {
    ...f,
    servicios: [...grouped, ...others],
  }
}
