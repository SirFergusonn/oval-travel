import { describe, expect, it } from 'vitest'
import {
  prepareFlights,
  validateStep,
  applyServiceUpdate,
  splitServiceByTraveler,
  mergeEquivalentFlights,
} from './itinerary-rules'
import { nuevoServicio } from './solicitud.types'
import type { SolicitudForm } from './solicitud.types'
import { restoreRequest } from './restore-request'

function createForm(): SolicitudForm {
  return {
    proyecto_id: 'proyecto-prueba',
    tipo_itinerario: 'solo_ida',
    comentarios: '',
    modalidad_movilidad: 'autogestionada',
    viajeros: [
      {
        empleado_id: 'viajero-1',
        nombre: 'Viajero uno',
        observaciones: '',
      },
      {
        empleado_id: 'viajero-2',
        nombre: 'Viajero dos',
        observaciones: '',
      },
    ],
    servicios: [],
  }
}

function createFlightForm(): SolicitudForm {
  const form = createForm()

  form.servicios = [{
    ...nuevoServicio('vuelo', form.viajeros),
    ciudad_origen: 'Bogotá',
    ciudad_destino: 'Medellín',
    fecha_inicio: '2027-01-15',
  }]

  return form
}

describe('Generación de itinerarios', () => {
  it('genera un vuelo para solo ida', () => {
    const result = prepareFlights(createForm(), 'solo_ida')
    expect(result.servicios).toHaveLength(1)
    expect(result.servicios[0].viajeros).toHaveLength(2)
  })

  it('genera automáticamente el regreso', () => {
    const result = prepareFlights(
      createFlightForm(), 'ida_vuelta',
    )

    expect(result.servicios).toHaveLength(2)
    expect(result.servicios[1].ciudad_origen).toBe('Medellín')
    expect(result.servicios[1].ciudad_destino).toBe('Bogotá')
  })

  it('sincroniza el regreso al modificar la ida', () => {
    const form = prepareFlights(
      createFlightForm(), 'ida_vuelta',
    )

    const result = applyServiceUpdate(form, {
      ...form.servicios[0],
      ciudad_destino: 'Cali',
    })

    expect(result.servicios[1].ciudad_origen).toBe('Cali')
    expect(result.servicios[1].ciudad_destino).toBe('Bogotá')
  })

  it('genera dos trayectos iniciales en multidestino', () => {
    const result = prepareFlights(
      createFlightForm(), 'multidestino',
    )

    expect(result.servicios).toHaveLength(2)
    expect(result.servicios[1].ciudad_origen).toBe('Medellín')
  })

  it('conserva los servicios de alojamiento', () => {
    const form = createFlightForm()
    const hotel = nuevoServicio('hotel', form.viajeros)
    form.servicios.push(hotel)

    const result = prepareFlights(form, 'ida_vuelta')

    expect(result.servicios).toContainEqual(hotel)
  })
})

describe('Viajes grupales personalizados', () => {
  it('separa un viajero sin perder sus preferencias', () => {
    const form = createFlightForm()
    const flight = form.servicios[0]

    flight.viajeros[1].equipaje_23kg = true
    flight.viajeros[1].preferencia_asiento = 'ventana'

    const result = splitServiceByTraveler(
      form, flight.id, 'viajero-2',
    )

    expect(result.servicios).toHaveLength(2)
    expect(result.servicios[0].viajeros).toHaveLength(1)
    expect(result.servicios[1].viajeros[0]).toMatchObject({
      empleado_id: 'viajero-2',
      equipaje_23kg: true,
      preferencia_asiento: 'ventana',
    })

    expect(form.servicios[0].viajeros).toHaveLength(2)
  })

  it('no separa un servicio con un solo viajero', () => {
    const form = createFlightForm()
    form.servicios[0].viajeros.pop()

    expect(splitServiceByTraveler(
      form, form.servicios[0].id, 'viajero-1',
    )).toBe(form)
  })

  it('reagrupa vuelos equivalentes', () => {
    const form = createFlightForm()
    const split = splitServiceByTraveler(
      form, form.servicios[0].id, 'viajero-2',
    )

    const result = mergeEquivalentFlights(split)

    expect(result.servicios).toHaveLength(1)
    expect(result.servicios[0].viajeros).toHaveLength(2)
  })

  it('conserva vuelos con fechas diferentes', () => {
    const form = createFlightForm()
    const split = splitServiceByTraveler(
      form, form.servicios[0].id, 'viajero-2',
    )

    split.servicios[1].fecha_inicio = '2027-01-16'

    expect(
      mergeEquivalentFlights(split).servicios,
    ).toHaveLength(2)
  })

  it('no consolida vuelos con viajeros repetidos', () => {
    const form = createFlightForm()
    form.servicios.push({
      ...form.servicios[0],
      id: 'otro-vuelo',
    })

    expect(
      mergeEquivalentFlights(form).servicios,
    ).toHaveLength(2)
  })

  it('recalcula habitaciones al personalizar alojamiento', () => {
    const form = createForm()
    const hotel = {
      ...nuevoServicio('hotel', form.viajeros),
      tipo_habitacion: 'Doble',
      cantidad_habitaciones: '1',
    }

    form.servicios = [hotel]

    const result = splitServiceByTraveler(
      form, hotel.id, 'viajero-2',
    )

    expect(result.servicios).toHaveLength(2)
    expect(result.servicios[0].cantidad_habitaciones).toBe('1')
    expect(result.servicios[1].cantidad_habitaciones).toBe('1')
  })
})

describe('Validación de solicitudes', () => {
  it('requiere un proyecto', () => {
    expect(validateStep({
      ...createForm(), proyecto_id: '',
    }, 0)).not.toBe('')
  })

  it('requiere viajeros', () => {
    expect(validateStep({
      ...createForm(), viajeros: [],
    }, 0)).not.toBe('')
  })

  it('acepta un vuelo válido de solo ida', () => {
    expect(validateStep(createFlightForm(), 1)).toBe('')
  })

  it('rechaza vuelos sin fecha', () => {
    const form = createFlightForm()
    form.servicios[0].fecha_inicio = ''

    expect(validateStep(form, 1)).not.toBe('')
  })

  it('rechaza vuelos con origen y destino iguales', () => {
    const form = createFlightForm()
    form.servicios[0].ciudad_destino = 'Bogotá'

    expect(validateStep(form, 1)).not.toBe('')
  })

  it('acepta una ida y vuelta completa', () => {
    const form = prepareFlights(
      createFlightForm(), 'ida_vuelta',
    )

    form.servicios[1].fecha_inicio = '2027-01-20'

    expect(validateStep(form, 1)).toBe('')
  })

  it('acepta movilidad autogestionada sin traslados', () => {
    expect(validateStep(createForm(), 3)).toBe('')
  })

  it('requiere traslado si se selecciona conductor', () => {
    expect(validateStep({
      ...createForm(), modalidad_movilidad: 'conductor',
    }, 3)).not.toBe('')
  })
})

describe('Recuperación de solicitudes', () => {
  it('recupera borradores y preferencias individuales', () => {
    const result = restoreRequest({
      id: 'solicitud-prueba',
      version: 1,
      estado: 'borrador',
      soy_solicitante: true,
      puedo_editar: true,
      proyecto: { id: 'proyecto-prueba' },
      tipo_itinerario: 'solo_ida',
      modalidad_movilidad: 'autogestionada',
      viajeros: [{
        empleado_id: 'viajero-1',
        nombre: 'Viajero uno',
      }],
      servicios: [{
        id: 'vuelo-1',
        tipo: 'vuelo',
        ciudad_origen: 'Bogotá',
        ciudad_destino: 'Medellín',
      }],
      asignaciones: [{
        servicio_id: 'vuelo-1',
        empleado_id: 'viajero-1',
        equipaje_23kg: true,
        preferencia_asiento: 'ventana',
      }],
    })

    expect(result.estado).toBe('borrador')
    expect(result.form.servicios[0].viajeros[0]).toMatchObject({
      empleado_id: 'viajero-1',
      equipaje_23kg: true,
      preferencia_asiento: 'ventana',
    })
  })

  it('rechaza solicitudes no editables', () => {
    expect(() => restoreRequest({
      soy_solicitante: true,
      puedo_editar: false,
      estado: 'confirmada',
    })).toThrow()
  })
})
