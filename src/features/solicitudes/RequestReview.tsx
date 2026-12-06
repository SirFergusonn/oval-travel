import { UserAvatar } from '../../components/shared/UserAvatar'
import { formatFlightPreference } from '../../config/flight-time'
import { FlightRoute } from '../../components/shared/FlightRoute'
import { useState } from 'react'
import {
  Plane, Hotel, Car, Users, Pencil,
} from 'lucide-react'

import type { travelService } from '../../services/travel.service'
import type { SolicitudForm } from './solicitud.types'

const GROUPS = [
  { tipo: 'vuelo', label: 'Vuelos', icon: Plane, step: 1 },
  { tipo: 'hotel', label: 'Alojamiento', icon: Hotel, step: 2 },
  { tipo: 'traslado', label: 'Movilidad', icon: Car, step: 3 },
] as const

const ITINERARIES = {
  solo_ida: 'Solo ida',
  ida_vuelta: 'Ida y vuelta',
  multidestino: 'Multidestino',
}

function formatDate(value: string) {
  if (!value) return 'Fecha por definir'

  const date = new Date(value + 'T12:00:00')

  if (Number.isNaN(date.getTime())) return value

  return date.toLocaleDateString('es-CO', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  })
}

function transportLabel(value: string) {
  if (value === 'uber_taxi') return 'Uber / Cabify'
  if (value === 'transporte_autorizado')
    return 'Conductor coordinado por Oval'

  return value || 'Transporte por definir'
}

export function RequestReview({
  avatarUsers = {},
  form,
  projectName,
  preferencias,
  onEdit,
  editingPending,
}: {
  avatarUsers?: Record<string, string>
  form: SolicitudForm
  projectName?: string
  preferencias: Awaited<ReturnType<typeof travelService.preferencias>>
  onEdit: (step: number) => void
  editingPending: boolean
}) {
  const [reviewView, setReviewView] =
    useState<'services' | 'travelers'>('services')

  return (
    <div className="space-y-4">
      <section className="ot-card space-y-2">
        <h2>Revisa tu viaje</h2>
        <p className="ot-muted text-sm">
          Verifica la información antes de continuar.
        </p>
      </section>

      <section className="ot-card space-y-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Users size={19} />
            <h3>Información general</h3>
          </div>

          <button
            type="button"
            className="ot-link flex items-center gap-1 text-sm"
            onClick={() => onEdit(0)}
          >
            <Pencil size={14} /> Editar
          </button>
        </div>

        <div className="ot-muted text-sm">
          {projectName && (
            <div className="font-medium mb-2">
              Proyecto: {projectName}
            </div>
          )}
          {ITINERARIES[form.tipo_itinerario]}
          {' · '}
          {form.viajeros.length}
          {form.viajeros.length === 1
            ? ' viajero' : ' viajeros'}
        </div>

        <div className="flex flex-wrap gap-2">
          {form.viajeros.map(v => (
            <span
              key={v.empleado_id}
              className="rounded-lg px-3 py-2 text-sm inline-flex items-center gap-2"
              style={{ background: 'var(--sunk)' }}
            >
              <UserAvatar
                userId={avatarUsers[v.empleado_id]}
                name={v.nombre}
                className="w-8 h-8 text-xs"
              />
              {v.nombre}
            </span>
          ))}
        </div>
      </section>


      <div
        className="flex gap-1 rounded-xl p-1"
        style={{ background: 'var(--sunk)' }}
        role="group"
        aria-label="Vista del itinerario"
      >
        {([
          ['services', 'Por servicio'],
          ['travelers', 'Por viajero'],
        ] as const).map(([value, label]) => (
          <button
            key={value}
            type="button"
            aria-pressed={reviewView === value}
            onClick={() => setReviewView(value)}
            className="flex-1 rounded-lg px-4 py-3 text-sm font-medium"
            style={{
              background: reviewView === value
                ? 'var(--accent-soft)'
                : 'transparent',
              border: reviewView === value
                ? '1px solid var(--accent)'
                : '1px solid transparent',
            }}
          >
            {label}
          </button>
        ))}
      </div>

      <section className="ot-card space-y-2">
        <div className="flex items-center justify-between">
          <h3>Movilidad</h3>
          <button
            type="button"
            className="ot-link text-sm"
            onClick={() => onEdit(3)}
          >
            Editar
          </button>
        </div>
        <p className="ot-muted text-sm">
          {form.modalidad_movilidad === 'autogestionada'
            ? 'Uber / Cabify · Gestión propia'
            : form.modalidad_movilidad === 'conductor'
              ? 'Conductor coordinado por Oval'
              : form.modalidad_movilidad === 'mixta'
                ? 'Uber / Cabify y conductor'
                : 'Modalidad por definir'}
        </p>
      </section>

      {reviewView === 'travelers' && (
<section className="ot-card space-y-4">
        <h3>Itinerario por viajero</h3>
        <p className="ot-muted text-sm">
          Comprueba las fechas y servicios de cada persona.
        </p>

        {form.viajeros.map(v => {
          const assigned = form.servicios
            .filter(s => s.viajeros.some(
              a => a.empleado_id === v.empleado_id,
            ))
            .sort((a, b) =>
              a.fecha_inicio.localeCompare(b.fecha_inicio),
            )

          return (
            <details key={v.empleado_id}
              className="rounded-lg border p-3 space-y-2"
              style={{ borderColor: 'var(--line)' }}>
              <summary className="cursor-pointer font-medium">
                <span className="inline-flex items-center gap-2">
                  <UserAvatar
                    userId={avatarUsers[v.empleado_id]}
                    name={v.nombre}
                    className="w-8 h-8 text-xs"
                  />
                  {v.nombre}
                </span>
                <span className="ot-muted block text-xs mt-1">
                  {assigned.filter(s => s.tipo === 'vuelo').length}
                  {' vuelos · '}
                  {assigned.filter(s => s.tipo === 'hotel').length}
                  {' alojamientos · '}
                  {assigned.filter(s => s.tipo === 'traslado').length}
                  {' traslados'}
                </span>
              </summary>

              {assigned.map(s => (
                <div key={s.id}
                  className="flex items-start gap-3 py-2">
                  {s.tipo === 'vuelo' ? <Plane size={18} /> :
                    s.tipo === 'hotel' ? <Hotel size={18} /> :
                    <Car size={18} />}
                  <div className="text-sm">
                    <div className="font-medium">
                      {s.tipo === 'vuelo'
                        ? `${s.ciudad_origen} → ${s.ciudad_destino}`
                        : s.tipo === 'hotel'
                          ? `Alojamiento en ${s.ciudad_destino}`
                          : `Traslado en ${s.ciudad_origen}`}
                    </div>
                    <div className="ot-muted text-xs">
                      {formatDate(s.fecha_inicio)}
                      {s.tipo === 'hotel' && s.fecha_fin &&
                        ` — ${formatDate(s.fecha_fin)}`}
                      {s.tipo === 'vuelo' &&
                        s.franja_horaria_preferida &&
                        ` · ${formatFlightPreference(s.franja_horaria_preferida)}`}
                    </div>
                  </div>
                </div>
              ))}
            </details>
          )
        })}
      </section>
      )}


      {reviewView === 'services' && GROUPS.map(group => {
        const services = form.servicios.filter(
          s => s.tipo === group.tipo,
        )

        const Icon = group.icon

        return (
          <section
            key={group.tipo}
            className="ot-card space-y-4"
          >
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Icon size={20} />
                <h3>{group.label}</h3>
              </div>

              <button
                type="button"
                className="ot-link flex items-center gap-1 text-sm"
                onClick={() => onEdit(group.step)}
              >
                <Pencil size={14} /> Editar
              </button>
            </div>

            {!services.length && (
              <p className="ot-muted text-sm">
                {group.tipo === 'vuelo'
                  ? 'No hay vuelos registrados.'
                  : 'No solicitado.'}
              </p>
            )}

            {services.map(s => {
              const nights =
                s.fecha_inicio && s.fecha_fin
                  ? Math.max(
                      0,
                      Math.round(
                        (Date.parse(s.fecha_fin) -
                          Date.parse(s.fecha_inicio)) /
                          86400000,
                      ),
                    )
                  : 0

              return (
                <div
                  key={s.id}
                  className="rounded-lg border p-3 space-y-2"
                  style={{ borderColor: 'var(--line)' }}
                >
                  {s.tipo === 'vuelo' ? (
                    <>
                      <FlightRoute
                        origin={s.ciudad_origen || 'Origen'}
                        destination={s.ciudad_destino || 'Destino'}
                        originCountry={s.pais_origen}
                        destinationCountry={s.pais_destino}
                      />
                      <p className="ot-muted text-xs">
                        Códigos de referencia
                      </p>
                    </>
                  ) : (
                    <div className="font-semibold text-base">
                      {s.tipo === 'hotel'
                        ? s.ciudad_destino || 'Ciudad por definir'
                        : `${s.direccion_recogida || 'Recogida'} → ${s.direccion_destino || 'Destino'}`}
                    </div>
                  )}

                  <div className="ot-muted text-sm">
                    {formatDate(s.fecha_inicio)}

                    {s.tipo === 'hotel' && s.fecha_fin && (
                      <> — {formatDate(s.fecha_fin)}</>
                    )}

                    {s.tipo === 'vuelo' &&
                      s.franja_horaria_preferida && (
                        <> · {formatFlightPreference(s.franja_horaria_preferida)}</>
                      )}

                    {s.tipo === 'traslado' && s.hora_inicio && (
                      <> · {s.hora_inicio.slice(0, 5)}</>
                    )}
                  </div>

                  {s.tipo === 'vuelo' && s.numero_vuelo_sugerido && (
                    <div className="text-sm">
                      Vuelo sugerido: {s.numero_vuelo_sugerido}
                    </div>
                  )}

                  {s.tipo === 'vuelo' && s.aerolinea && (
                    <div className="text-sm">
                      Aerolínea preferida: {s.aerolinea}
                    </div>
                  )}

                  {s.tipo === 'hotel' && (
                    <div className="text-sm space-y-1">
                      {nights > 0 && (
                        <div>
                          {nights} {nights === 1 ? 'noche' : 'noches'}
                        </div>
                      )}

                      <div>
                        {s.cantidad_habitaciones || 'Cantidad por definir'}
                        {' · '}
                        {s.tipo_habitacion || 'Habitación por definir'}
                      </div>

                      {s.nombre_hotel && (
                        <div>{s.nombre_hotel}</div>
                      )}
                    </div>
                  )}

                  {s.tipo === 'traslado' && (
                    <div className="text-sm">
                      {transportLabel(s.tipo_transporte)}
                    </div>
                  )}

                  <div
                    className="border-t pt-3 space-y-2"
                    style={{ borderColor: 'var(--line)' }}
                  >
                    {s.viajeros.map(a => {
                      const traveler = form.viajeros.find(
                        v => v.empleado_id === a.empleado_id,
                      )

                      const pref = preferencias.find(
                        item => item.empleado_id === a.empleado_id,
                      )

                      const bags = [
                        (a.equipaje_mochila ?? pref?.equipaje_mochila) && 'Mochila',
                        (a.equipaje_10kg ?? pref?.equipaje_10kg) && '10 kg',
                        (a.equipaje_15kg ?? pref?.equipaje_15kg) && '15 kg',
                        (a.equipaje_23kg ?? pref?.equipaje_23kg) && '23 kg',
                      ].filter(Boolean)

                      const inherited = !pref && [
                        a.equipaje_mochila,
                        a.equipaje_10kg,
                        a.equipaje_15kg,
                        a.equipaje_23kg,
                      ].some(value => value === undefined)

                      const seat =
                        a.preferencia_asiento ??
                        pref?.preferencia_asiento

                      return (
                        <div
                          key={a.empleado_id}
                          className="text-sm space-y-1"
                        >
                          <div className="font-medium flex items-center gap-2">
                            <UserAvatar
                              userId={avatarUsers[a.empleado_id]}
                              name={traveler?.nombre || 'Viajero'}
                              className="w-7 h-7 text-xs"
                            />
                            {traveler?.nombre || 'Viajero'}
                          </div>

                          {s.tipo === 'vuelo' && (
                            <div className="ot-muted text-xs">
                              {[
                                bags.join(' · '),
                                inherited
                                  ? 'Preferencias restantes según perfil'
                                  : !bags.length
                                    ? 'Sin equipaje adicional'
                                    : '',
                                seat
                                  ? 'Asiento: ' + seat
                                  : 'Asiento según perfil',
                              ].filter(Boolean).join(' · ')}
                            </div>
                          )}
                        </div>
                      )
                    })}

                    {!s.viajeros.length && (
                      <p className="ot-muted text-sm">
                        Sin viajeros asignados.
                      </p>
                    )}
                  </div>
                </div>
              )
            })}
          </section>
        )
      })}

      <p className="ot-muted text-sm px-2">
        {editingPending
          ? 'Los cambios actualizarán tu solicitud.'
          : 'Tu solicitud será enviada al equipo administrativo para su gestión.'}
      </p>
    </div>
  )
}
