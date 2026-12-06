import { CityAutocomplete } from '../../components/shared/CityAutocomplete'
import { useState } from 'react'
import { FlightRoute } from '../../components/shared/FlightRoute'
import { suggestedRooms } from './room-rules'
import type { travelService } from '../../services/travel.service'
import {
  AEROPUERTOS, AEROLINEAS,
  PAISES, ZONAS_HORARIAS,
} from '../../config/travel-catalogs'
import { Plane, Hotel, Car, Trash2 } from 'lucide-react'
import { Button } from '../../components/ui/Button'
import { Field } from '../../components/ui/Field'
import { EQUIPAJES, PREFERENCIAS_ASIENTO } from '../../config/travel'
import type {
  Servicio,
  Viajero,
  Asignacion,
} from './solicitud.types'

interface Props {
  servicio: Servicio
  viajeros: Viajero[]
  preferencias?: Awaited<
    ReturnType<typeof travelService.preferencias>
  >
  index: number
  title?: string
  lockedRoute?: boolean
  removable?: boolean
  flights?: Servicio[]
  onChange: (value: Servicio) => void
  onPersonalize?: (travelerId: string) => void
  onRemove: () => void
}

const labels = {
  vuelo: 'Vuelo',
  hotel: 'Alojamiento',
  traslado: 'Traslado',
}

const icons = {
  vuelo: Plane,
  hotel: Hotel,
  traslado: Car,
}

export function ServiceEditor({
  servicio: s,
  viajeros,
  preferencias = [],
  index,
  title,
  lockedRoute = false,
  removable = true,
  flights = [],
  onChange,
  onPersonalize,
  onRemove,
}: Props) {
  const Icon = icons[s.tipo]
  const [expanded, setExpanded] = useState(true)

  function update<K extends keyof Servicio>(
    key: K,
    value: Servicio[K],
  ) {
    onChange({ ...s, [key]: value })
  }

  function textField(
    key: Exclude<keyof Servicio, 'viajeros' | 'tipo'>,
    label: string,
    type = 'text',
  ) {
    if (key === 'ciudad_origen' || key === 'ciudad_destino') {
      const countryKey = key === 'ciudad_origen'
        ? 'pais_origen'
        : 'pais_destino'

      const airportKey = key === 'ciudad_origen'
        ? 'aeropuerto_origen'
        : 'aeropuerto_destino'

      return (
        <CityAutocomplete
          label={label}
          value={s[key]}
          disabled={lockedRoute}
          onChange={value => onChange({
            ...s,
            [key]: value,
            [countryKey]: '',
            [airportKey]: '',
          })}
          onSelect={city => onChange({
            ...s,
            [key]: city.city,
            [countryKey]: city.country,
            [airportKey]: '',
          })}
        />
      )
    }

    const options =
      key.startsWith('pais_') ? PAISES :
      key.startsWith('zona_horaria_') ? ZONAS_HORARIAS :
      key === 'aerolinea' ? AEROLINEAS :
      key === 'tipo_habitacion'
        ? ['Individual', 'Doble', 'Twin', 'Suite'] :
      key === 'tipo_transporte'
        ? ['Taxi', 'Uber', 'Transporte contratado'] :
      []

    if (key === 'tipo_transporte' || key === 'sentido_traslado') {
      const choices = key === 'tipo_transporte'
        ? [
            ['uber_taxi', 'Uber / Cabify (registro anterior)'],
            ['transporte_autorizado', 'Conductor coordinado por Oval'],
          ]
        : [
            ['hacia_aeropuerto', 'Hacia el aeropuerto'],
            ['desde_aeropuerto', 'Desde el aeropuerto'],
            ['otro_recorrido', 'Otro recorrido'],
          ]

      return (
        <label className="block space-y-1.5">
          <span className="text-sm font-medium">{label}</span>
          <select
            className="ot-input w-full min-h-11"
            value={s[key]}
            onChange={e => update(key, e.target.value)}
          >
            <option value="">Seleccionar</option>
            {choices.map(([value, name]) => (
              <option key={value} value={value}>{name}</option>
            ))}
          </select>
        </label>
      )
    }

    if (key === 'tipo_habitacion') {
      const rooms = [
        ['Individual', 'Una persona'],
        ['Doble', 'Cama doble'],
        ['Twin', 'Dos camas'],
        ['Suite', 'Habitación superior'],
      ]

      return (
        <div className="space-y-2 sm:col-span-2">
          <div className="text-sm font-medium">
            Tipo de habitación
          </div>
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
            {rooms.map(([value, description]) => {
              const active = s.tipo_habitacion === value

              return (
                <button
                  key={value}
                  type="button"
                  aria-pressed={active}
                  onClick={() =>
                    onChange({
                      ...s,
                      tipo_habitacion: value,
                      cantidad_habitaciones:
                        s.cantidad_habitaciones ||
                        String(suggestedRooms(value, s.viajeros.length)),
                    })
                  }
                  className="rounded-lg border p-3 text-left transition-colors"
                  style={{
                    borderColor: active
                      ? 'var(--accent)' : 'var(--line)',
                    background: active
                      ? 'var(--accent-soft)' : 'var(--surface)',
                  }}
                >
                  <div className="font-semibold text-sm">
                    {value}
                  </div>
                  <div className="ot-muted text-xs mt-1">
                    {description}
                  </div>
                </button>
              )
            })}
          </div>
        </div>
      )
    }

    const airports = key.startsWith('aeropuerto_')
    const listId = `${s.id}-${key}`

    return (
      <div>
        <Field
          label={label}
          type={type}
          disabled={
            lockedRoute &&
            (
              key.startsWith('ciudad_') ||
              key.startsWith('pais_')
            )
          }
          min={type === 'number' ? 1 : undefined}
          list={options.length || airports ? listId : undefined}
          value={s[key]}
          onChange={e => update(
            key,
            airports
              ? e.target.value.toUpperCase()
              : e.target.value,
          )}
        />

        {(options.length > 0 || airports) && (
          <datalist id={listId}>
            {airports
              ? AEROPUERTOS.map(a => (
                  <option key={a.code} value={a.code}>
                    {a.city}
                  </option>
                ))
              : options.map(value => (
                  <option key={value} value={value} />
                ))}
          </datalist>
        )}
      </div>
    )
  }

  function toggleTraveler(id: string) {
    const exists = s.viajeros.some(v => v.empleado_id === id)

    update(
      'viajeros',
      exists
        ? s.viajeros.filter(v => v.empleado_id !== id)
        : [
            ...s.viajeros,
            { empleado_id: id, observaciones: '' },
          ],
    )
  }

  function updateAssignment(
    id: string,
    patch: Partial<Asignacion>,
  ) {
    update(
      'viajeros',
      s.viajeros.map(v =>
        v.empleado_id === id ? { ...v, ...patch } : v,
      ),
    )
  }

  return (
    <section className="ot-card ot-service-editor space-y-4">
      <header className="flex items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <div
            className="p-2.5 rounded-lg"
            style={{
              background: 'var(--accent-soft)',
              color: 'var(--accent)',
            }}
          >
            <Icon size={20} />
          </div>
          <h3>
              {s.tipo === 'vuelo'
                ? `Trayecto ${index + 1}`
                : title ?? `${labels[s.tipo]} ${index + 1}`}
            </h3>
        </div>

        {removable && (<Button
          onClick={onRemove}
          aria-label={`Eliminar ${labels[s.tipo]}`}
        >
          <Trash2 size={16} />
        </Button>)}
      </header>

      {s.tipo === 'vuelo' && (
        <FlightRoute
          origin={s.ciudad_origen || 'Origen'}
          destination={s.ciudad_destino || 'Destino'}
          originCountry={s.pais_origen}
          destinationCountry={s.pais_destino}
          originAirport={s.aeropuerto_origen}
          destinationAirport={s.aeropuerto_destino}
        />
      )}

      <div className="flex flex-wrap items-center gap-x-3 gap-y-1 ot-muted text-xs">
        {s.fecha_inicio && <span>{s.fecha_inicio}</span>}
        {s.tipo === 'vuelo' && s.aerolinea && (
          <span>{s.aerolinea}</span>
        )}
        {s.tipo === 'vuelo' && s.franja_horaria_preferida && (
          <span>{s.franja_horaria_preferida}</span>
        )}
        <span>
          {s.viajeros.length} {s.viajeros.length === 1 ? 'viajero' : 'viajeros'}
        </span>
      </div>

      <button
        type="button"
        className="ot-btn w-full"
        aria-expanded={expanded}
        aria-controls={`service-${s.id}`}
        onClick={() => setExpanded(value => !value)}
      >
        {expanded ? 'Ocultar detalles' : 'Editar detalles'}
        <span aria-hidden="true">{expanded ? '⌃' : '⌄'}</span>
      </button>

      <div
        id={`service-${s.id}`}
        hidden={!expanded}
        className="space-y-4"
      >

      <div
        className="rounded-lg px-4 py-3 space-y-2"
        style={{ background: 'var(--sunk)' }}
      >
        <div className="text-sm font-medium">
          {s.viajeros.length > 1 ? 'Itinerario compartido' : 'Asignación del servicio'}
        </div>

        <div className="ot-muted text-sm">
          {viajeros
            .filter(v => s.viajeros.some(
              a => a.empleado_id === v.empleado_id,
            ))
            .map(v => v.nombre)
            .join(' · ') || 'Sin viajeros asignados'}
        </div>

        {onPersonalize &&
          s.tipo !== 'traslado' &&
          s.viajeros.length > 1 && (
            <details>
              <summary className="cursor-pointer ot-link text-sm">
                Personalizar para un viajero
              </summary>

              <p className="ot-muted text-xs mt-2">
                Cambia las fechas o condiciones de una persona
                sin modificar las de los demás.
              </p>

              <div className="flex flex-wrap gap-2 mt-3">
                {viajeros
                  .filter(v => s.viajeros.some(
                    a => a.empleado_id === v.empleado_id,
                  ))
                  .map(v => (
                    <Button
                      key={v.empleado_id}
                      onClick={() => onPersonalize(v.empleado_id)}
                    >
                      {v.nombre}
                    </Button>
                  ))}
              </div>
            </details>
          )}
      </div>

      {s.tipo === 'vuelo' && (
        <>
          {lockedRoute && (
            <div
              className="rounded-xl p-4 space-y-1"
              style={{ background: 'var(--sunk)' }}
            >
              <div className="ot-muted text-xs">
                Ruta de regreso automática
              </div>
              <div className="font-semibold text-base">
                {s.ciudad_origen || 'Destino de ida'}
                {' → '}
                {s.ciudad_destino || 'Origen de ida'}
              </div>
            </div>
          )}

          <div className="grid sm:grid-cols-2 gap-4">
            {!lockedRoute && (
              <>
                {textField('ciudad_origen', 'Ciudad de origen')}
                {textField('ciudad_destino', 'Ciudad de destino')}
                {textField('pais_origen', 'País de origen')}
                {textField('pais_destino', 'País de destino')}
              </>
            )}
            {textField(
              'fecha_inicio',
              lockedRoute ? 'Fecha de regreso' : 'Fecha de salida',
              'date',
            )}
            {textField('aerolinea', 'Aerolínea preferida')}
          </div>

          <label className="block space-y-1">
            <span>Franja horaria preferida</span>
            <select
              className="ot-input w-full min-h-11"
              value={s.franja_horaria_preferida}
              onChange={e =>
                update('franja_horaria_preferida', e.target.value)
              }
            >
              <option value="">Sin preferencia</option>
              {[
                'Madrugada',
                'Mañana',
                'Tarde',
                'Noche',
              ].map(value => (
                <option key={value} value={value}>
                  {value}
                </option>
              ))}
              {s.franja_horaria_preferida &&
                !['Madrugada', 'Mañana', 'Tarde', 'Noche']
                  .includes(s.franja_horaria_preferida) && (
                <option value={s.franja_horaria_preferida}>
                  {s.franja_horaria_preferida}
                </option>
              )}
            </select>
          </label>
        </>
      )}

      {s.tipo === 'hotel' && (
        <>
          <div className="grid sm:grid-cols-2 gap-4">
            {textField('ciudad_destino', 'Ciudad')}
            {textField('pais_destino', 'País')}
            {textField('nombre_hotel', 'Hotel preferido')}
            {textField('fecha_inicio', 'Entrada', 'date')}
            {textField('fecha_fin', 'Salida', 'date')}
            {textField('tipo_habitacion', 'Tipo de habitación')}
            <div className="space-y-2">
              {textField(
                'cantidad_habitaciones',
                'Cantidad de habitaciones',
                'number',
              )}
              {s.tipo_habitacion && s.viajeros.length > 0 && (
                <button
                  type="button"
                  className="ot-link text-xs"
                  onClick={() =>
                    update(
                      'cantidad_habitaciones',
                      String(suggestedRooms(s.tipo_habitacion, s.viajeros.length)),
                    )
                  }
                >
                  Usar {suggestedRooms(s.tipo_habitacion, s.viajeros.length)} habitaciones sugeridas
                </button>
              )}
            </div>
          </div>

          {s.fecha_inicio && s.fecha_fin && (
            <p className="ot-muted">
              Noches: {Math.max(
                0,
                Math.round(
                  (Date.parse(s.fecha_fin) -
                    Date.parse(s.fecha_inicio)) / 86400000,
                ),
              )}
            </p>
          )}
        </>
      )}

      {s.tipo === 'traslado' && (
        <div className="grid sm:grid-cols-2 gap-4">
          {flights.length > 0 && (
            <div className="sm:col-span-2 space-y-2">
              <div className="font-medium text-sm">
                Usar información de un vuelo
              </div>
              <div className="flex flex-wrap gap-2">
                {flights.map((flight, i) => (
                  <div
                    key={flight.id}
                    className="rounded-lg border p-3 space-y-2"
                    style={{ borderColor: 'var(--line)' }}
                  >
                    <div className="text-sm font-medium">
                      {flight.ciudad_origen || 'Origen'}
                      {' → '}
                      {flight.ciudad_destino || 'Destino'}
                    </div>
                    <div className="ot-muted text-xs">
                      Trayecto {i + 1}
                      {flight.fecha_inicio
                        ? ' · ' + flight.fecha_inicio : ''}
                    </div>
                    <div className="flex flex-wrap gap-2">
                      <Button
                        onClick={() => onChange({
                          ...s,
                          ciudad_origen: flight.ciudad_origen,
                          ciudad_destino: flight.ciudad_origen,
                          pais_origen: flight.pais_origen,
                          pais_destino: flight.pais_origen,
                          fecha_inicio: flight.fecha_inicio,
                          sentido_traslado: 'hacia_aeropuerto',
                        })}
                      >
                        Hacia aeropuerto
                      </Button>
                      <Button
                        onClick={() => onChange({
                          ...s,
                          ciudad_origen: flight.ciudad_destino,
                          ciudad_destino: flight.ciudad_destino,
                          pais_origen: flight.pais_destino,
                          pais_destino: flight.pais_destino,
                          sentido_traslado: 'desde_aeropuerto',
                        })}
                      >
                        Desde aeropuerto
                      </Button>
                    </div>
                  </div>
                ))}
              </div>
              <p className="ot-muted text-xs">
                Opcional. Puedes ajustar todos los datos.
              </p>
            </div>
          )}
          {textField('ciudad_origen', 'Ciudad de recogida')}
          {textField('ciudad_destino', 'Ciudad de destino')}
          {textField('sentido_traslado', 'Tipo de recorrido')}
          {s.tipo_transporte !== 'transporte_autorizado' && (
            textField('tipo_transporte', 'Tipo de transporte')
          )}
          {textField('fecha_inicio', 'Fecha de recogida', 'date')}
          {textField('hora_inicio', 'Hora de recogida', 'time')}
          {textField('direccion_recogida', 'Punto de recogida')}
          {textField('direccion_destino', 'Lugar de destino')}
        </div>
      )}

      <div
        className="border-t pt-4 space-y-3"
        style={{ borderColor: 'var(--line)' }}
      >
        <h3>Viajeros asignados</h3>

        {viajeros.map(v => {
          const a = s.viajeros.find(
            item => item.empleado_id === v.empleado_id,
          )

          const pref = preferencias.find(
            item => item.empleado_id === v.empleado_id,
          )

          return (
            <div
              key={v.empleado_id}
              className="rounded-lg border p-3 space-y-3"
              style={{ borderColor: 'var(--line)' }}
            >
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={!!a}
                  onChange={() => toggleTraveler(v.empleado_id)}
                />
                <span className="font-medium">{v.nombre}</span>
              </label>

              {a && s.tipo === 'vuelo' && (
                <details className="space-y-2">
                  <summary className="cursor-pointer py-2">
                    <span className="font-medium text-sm">
                      Preferencias de viaje
                    </span>
                    <span className="ot-muted block text-xs mt-1">
                      {EQUIPAJES
                        .filter(eq =>
                          a[eq.key] ?? pref?.[eq.key] ?? false,
                        )
                        .map(eq => eq.label)
                        .join(' · ') || 'Sin equipaje seleccionado'}
                      {' · '}
                      {PREFERENCIAS_ASIENTO.find(option =>
                        option.value === (
                          a.preferencia_asiento ??
                          pref?.preferencia_asiento ??
                          'indiferente'
                        ),
                      )?.label}
                    </span>
                  </summary>
                  <div
                    className="rounded-lg p-3 space-y-1"
                    style={{ background: 'var(--sunk)' }}
                  >
                    <div className="text-xs font-semibold">
                      Preferencias de viaje
                    </div>
                    <p className="ot-muted text-xs">
                      Ajusta las preferencias para este vuelo.
                    </p>
                    {pref?.aerolinea_preferida && (
                      <p className="ot-muted text-xs">
                        Aerolínea habitual: {pref.aerolinea_preferida}
                      </p>
                    )}
                  </div>

                  <div className="space-y-2">
                    <div className="text-sm font-medium">
                      Equipaje
                    </div>

                    <div className="flex flex-wrap gap-2">
                      {EQUIPAJES.map(eq => {
                        const selected =
                          a[eq.key] ?? pref?.[eq.key] ?? false

                        return (
                          <button
                            key={eq.key}
                            type="button"
                            aria-pressed={selected}
                            onClick={() =>
                              updateAssignment(v.empleado_id, {
                                [eq.key]: !selected,
                              })
                            }
                            className="rounded-lg border px-3 py-2 text-sm font-medium"
                            style={{
                              borderColor: selected
                                ? 'var(--accent)'
                                : 'var(--line)',
                              background: selected
                                ? 'var(--accent-soft)'
                                : 'transparent',
                              color: selected
                                ? 'var(--accent)'
                                : undefined,
                            }}
                          >
                            {selected ? '✓ ' : ''}
                            {eq.label}
                          </button>
                        )
                      })}
                    </div>
                  </div>

                  <div className="space-y-2">
                    <div className="text-sm font-medium">
                      Asiento preferido
                    </div>

                    <div className="flex flex-wrap gap-2">
                      {PREFERENCIAS_ASIENTO.map(option => {
                        const selected = (
                          a.preferencia_asiento ??
                          pref?.preferencia_asiento ??
                          'indiferente'
                        ) === option.value

                        return (
                          <button
                            key={option.value}
                            type="button"
                            aria-pressed={selected}
                            onClick={() =>
                              updateAssignment(v.empleado_id, {
                                preferencia_asiento: option.value,
                              })
                            }
                            className="rounded-lg border px-3 py-2 text-sm font-medium"
                            style={{
                              borderColor: selected
                                ? 'var(--accent)'
                                : 'var(--line)',
                              background: selected
                                ? 'var(--accent-soft)'
                                : 'transparent',
                            }}
                          >
                            {option.label}
                          </button>
                        )
                      })}
                    </div>
                  </div>

                  <button
                    type="button"
                    className="ot-link text-xs"
                    onClick={() =>
                      updateAssignment(v.empleado_id, {
                        equipaje_mochila: undefined,
                        equipaje_10kg: undefined,
                        equipaje_15kg: undefined,
                        equipaje_23kg: undefined,
                        preferencia_asiento: undefined,
                      })
                    }
                  >
                    Restablecer preferencias del perfil
                  </button>
                </details>
              )}
            </div>
          )
        })}
      </div>

      </div>
    </section>
  )
}
