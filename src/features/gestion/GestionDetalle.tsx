import { formatFlightPreference } from '../../config/flight-time'
import { createId } from '../../lib/utils'
import { errorMessage as message } from '../viajes/trip-detail'
import { ReservaOperaciones } from './ReservaOperaciones'
import { useState } from 'react'
import { useParams, Link } from 'react-router-dom'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import { ArrowLeft, Plane, Hotel, Car } from 'lucide-react'
import { toast } from 'sonner'
import { supabase } from '../../lib/supabase'
import { StatusBadge } from '../../components/ui/StatusBadge'
import type { Database, Json } from '../../types/database.types'

type Tipo = Database['public']['Enums']['tipo_servicio']
type Estado = Database['public']['Enums']['estado_solicitud']

type Servicio = {
  id: string
  tipo: Tipo
  cancelado: boolean
  [key: string]: unknown
}

type Viajero = {
  solicitud_viajero_id: string
  nombre: string
}

type Asignacion = {
  servicio_id: string
  solicitud_viajero_id: string
  preferencia_asiento?: string
  equipaje_mochila?: boolean
  equipaje_10kg?: boolean
  equipaje_15kg?: boolean
  equipaje_23kg?: boolean
  asiento_asignado?: string
}

type Reserva = {
  id: string
  tipo: Tipo
  proveedor: string
  localizador: string
  fecha_reserva: string
  cancelada: boolean
  instrucciones: string
  viajeros: Asignacion[]
  cantidad_adjuntos: number
}

type Detalle = {
  id: string
  consecutivo: number
  version: number
  estado: Estado
  puedo_gestionar: boolean
  modalidad_movilidad?: string
  proyecto: { nombre: string; codigo: string }
  viajeros: Viajero[]
  servicios: Servicio[]
  asignaciones: Asignacion[]
  reservas: Reserva[]
  historial: {
    evento: string
    descripcion: string
    created_at: string
  }[]
}

const labels: Record<Tipo, string> = {
  vuelo: 'Vuelo',
  hotel: 'Alojamiento',
  traslado: 'Traslado',
}

const icons = {
  vuelo: Plane,
  hotel: Hotel,
  traslado: Car,
}

const inputClass =
  'w-full rounded-lg border p-3 bg-transparent text-sm'

const buttonClass =
  'rounded-lg border px-4 py-2 text-sm font-medium'

const primaryClass =
  'rounded-lg px-4 py-2 text-sm font-medium text-white'

type Campo = [string, string, string]

const campos: Record<Tipo, Campo[]> = {
  vuelo: [
    ['ciudad_origen', 'Ciudad de origen', 'text'],
    ['ciudad_destino', 'Ciudad de destino', 'text'],
    ['aerolinea', 'Aerolínea', 'text'],
    ['numero_vuelo', 'Número de vuelo confirmado', 'text'],
    ['aeropuerto_origen', 'Aeropuerto de salida', 'text'],
    ['aeropuerto_destino', 'Aeropuerto de llegada', 'text'],
    ['fecha_inicio', 'Fecha de salida', 'date'],
    ['hora_inicio', 'Hora de salida', 'time'],
    ['fecha_fin', 'Fecha de llegada', 'date'],
    ['hora_fin', 'Hora de llegada', 'time'],
    ['zona_horaria_inicio', 'Zona horaria de salida', 'text'],
    ['zona_horaria_fin', 'Zona horaria de llegada', 'text'],
  ],
  hotel: [
    ['ciudad_destino', 'Ciudad', 'text'],
    ['nombre_hotel', 'Hotel', 'text'],
    ['direccion_hotel', 'Dirección del hotel', 'text'],
    ['fecha_inicio', 'Check-in', 'date'],
    ['fecha_fin', 'Check-out', 'date'],
    ['tipo_habitacion', 'Tipo de habitación', 'text'],
    ['cantidad_habitaciones', 'Habitaciones', 'number'],
  ],
  traslado: [
    ['fecha_inicio', 'Fecha del traslado', 'date'],
    ['hora_inicio', 'Hora de recogida', 'time'],
    ['direccion_recogida', 'Punto de recogida', 'text'],
    ['direccion_destino', 'Lugar de destino', 'text'],
  ],
}

function txt(value: unknown): string {
  return value === null || value === undefined
    ? ''
    : String(value)
}

function title(s: Servicio) {
  if (s.tipo === 'hotel') {
    return txt(s.nombre_hotel || s.ciudad_destino)
      || 'Alojamiento'
  }

  if (s.tipo === 'traslado') {
    return [
      txt(s.direccion_recogida),
      txt(s.direccion_destino),
    ].filter(Boolean).join(' → ') || 'Traslado'
  }

  return [
    txt(s.ciudad_origen),
    txt(s.ciudad_destino),
  ].filter(Boolean).join(' → ') || 'Vuelo'
}

function today() {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Bogota',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date())
}

function key(a: Asignacion) {
  return `${a.servicio_id}:${a.solicitud_viajero_id}`
}

function Field({
  label, value, onChange, type = 'text', placeholder,
}: {
  label: string
  value: string
  onChange: (value: string) => void
  type?: string
  placeholder?: string
}) {
  return (
    <label className="block space-y-1">
      <span className="ot-muted text-sm">{label}</span>
      <input
        type={type}
        placeholder={placeholder}
        className={inputClass}
        style={{ borderColor: 'var(--line)' }}
        value={value}
        min={type === 'number' ? 0 : undefined}
        onChange={e => onChange(e.target.value)}
      />
    </label>
  )
}

export function GestionDetalle() {
  const { id = '' } = useParams()
  const client = useQueryClient()

  const [busy, setBusy] = useState(false)
  const [editing, setEditing] = useState<Servicio | null>(null)
  const [values, setValues] = useState<Record<string, string>>({})
  const [motivo, setMotivo] = useState('')
  const [reservationType, setReservationType] =
    useState<Tipo | null>(null)

  const [selected, setSelected] = useState<string[]>([])
  const [seats, setSeats] = useState<Record<string, string>>({})
  const [provider, setProvider] = useState('')
  const [locator, setLocator] = useState('')
  const [date, setDate] = useState(today)
  const [cost, setCost] = useState('')
  const [corporate, setCorporate] = useState(false)
  const [instructions, setInstructions] = useState('')
  const [registrationKey, setRegistrationKey] = useState('')

  const query = useQuery({
    queryKey: ['gestion', 'detalle', id],
    enabled: Boolean(id),
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'detalle_solicitud',
        { p_solicitud_id: id },
      )
      if (error) throw error
      return data as unknown as Detalle
    },
  })

  const progress = useQuery({
    queryKey: ['gestion', 'progreso', id],
    enabled: Boolean(query.data?.puedo_gestionar),
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'progreso_solicitud',
        { p_solicitud_id: id },
      )
      if (error) throw error
      return data?.[0]
    },
  })

  const d = query.data

  async function refresh() {
    await client.invalidateQueries({ queryKey: ['gestion'] })
  }

  async function run(action: () => Promise<void>, success: string) {
    if (busy) return
    setBusy(true)

    try {
      await action()
      toast.success(success)
      await refresh()
    } catch (error) {
      toast.error(message(error))
      await refresh()
    } finally {
      setBusy(false)
    }
  }

  if (query.isPending) {
    return <p className="ot-muted">Cargando solicitud...</p>
  }

  if (query.isError || !d) {
    return (
      <div className="space-y-4">
        <Link to="/gestion">Volver a la bandeja</Link>
        <p className="ot-error">{message(query.error)}</p>
      </div>
    )
  }

  if (!d.puedo_gestionar) {
    return <p>No tienes permisos para gestionar esta solicitud.</p>
  }

  const detail = d

  const active = detail.servicios.filter(s => !s.cancelado)

  const covered = new Set(
    detail.reservas
      .filter(r => !r.cancelada)
      .flatMap(r => r.viajeros.map(key))
  )

  const pending = detail.asignaciones.filter(a =>
    !covered.has(key(a)) &&
    active.some(s => s.id === a.servicio_id)
  )

  const canEdit =
    detail.estado === 'en_gestion' ||
    detail.estado === 'confirmada'

  function travelerName(a: Asignacion) {
    return detail.viajeros.find(v =>
      v.solicitud_viajero_id === a.solicitud_viajero_id
    )?.nombre || 'Viajero'
  }

  function editService(s: Servicio) {
    setEditing(s)
    setMotivo('Confirmación de datos definitivos')
    setValues(Object.fromEntries(
      campos[s.tipo].map(([field, , type]) => [
        field,
        type === 'time'
          ? txt(s[field]).slice(0, 5)
          : txt(s[field]),
      ])
    ))
  }

  async function saveService() {
    if (!editing) return

    const payload: Record<string, Json> = {}

    for (const [field, , type] of campos[editing.tipo]) {
      const value = values[field] || ''

      payload[field] = value
        ? type === 'number' ? Number(value) : value
        : null
    }

    await run(async () => {
      const { error } = await supabase.rpc(
        'actualizar_servicio_definitivo',
        {
          p_solicitud_id: detail.id,
          p_servicio_id: editing.id,
          p_version: detail.version,
          p_datos: payload,
          p_motivo: motivo.trim(),
        },
      )
      if (error) throw error
      setEditing(null)
    }, 'Datos definitivos actualizados.')
  }

  function openReservation(tipo: Tipo) {
    setReservationType(tipo)
    setSelected(pending.filter(a =>
      active.some(s =>
        s.id === a.servicio_id && s.tipo === tipo
      )
    ).map(key))

    setProvider('')
    setLocator('')
    setDate(today())
    setCost('')
    setCorporate(false)
    setInstructions('')
    setSeats({})
    setRegistrationKey(createId())
  }

  async function saveReservation() {
    if (!reservationType) return

    const transfer = reservationType === 'traslado'

    if (!selected.length || !date) {
      toast.error('Selecciona viajeros y fecha de reserva.')
      return
    }

    if (
      !transfer &&
      (!provider.trim() || !locator.trim() ||
        !cost.trim() || !Number.isFinite(Number(cost)) ||
        Number(cost) < 0)
    ) {
      toast.error(
        reservationType === 'vuelo'
          ? 'Completa la aerolínea, el código de reserva y el costo.'
          : 'Completa el nombre del hotel, el número de reserva y el costo.'
      )
      return
    }

    if (transfer && !instructions.trim()) {
      toast.error('Indica las instrucciones del traslado.')
      return
    }

    const assignments = pending
      .filter(a =>
        selected.includes(key(a)) &&
        active.some(s =>
          s.id === a.servicio_id &&
          s.tipo === reservationType
        )
      )
      .map(a => ({
        servicio_id: a.servicio_id,
        solicitud_viajero_id: a.solicitud_viajero_id,
        asiento_asignado: seats[key(a)] || null,
      }))

    if (!assignments.length) {
      toast.error('No hay asignaciones pendientes seleccionadas.')
      return
    }

    await run(async () => {
      const args = {
        p_solicitud_id: detail.id,
        p_version: detail.version,
        p_clave_registro: registrationKey,
        p_tipo: reservationType,
        p_proveedor: provider || null,
        p_localizador: locator || null,
        p_fecha_reserva: date,
        p_tarifa_corporativa: transfer ? null : corporate,
        p_instrucciones: instructions || null,
        p_observaciones_administrativas: null,
        p_valor_cop: transfer ? null : Number(cost),
        p_asignaciones: assignments,
      }

      const { error } = await supabase.rpc(
        'registrar_reserva',
        args as unknown as
          Database['public']['Functions']['registrar_reserva']['Args'],
      )

      if (error) throw error
      setReservationType(null)
    }, 'Reserva registrada correctamente.')
  }

  async function cancelService(service: Servicio) {
    const reason = window.prompt('Motivo de cancelación del servicio')
    if (!reason?.trim()) return
    if (!window.confirm('¿Cancelar este servicio?')) return

    await run(async () => {
      const { error } = await supabase.rpc('cancelar_servicio', {
        p_solicitud_id: detail.id,
        p_servicio_id: service.id,
        p_version: detail.version,
        p_motivo: reason.trim(),
      })
      if (error) throw error
    }, 'Servicio cancelado.')
  }

  async function cancelRequest() {
    const reason = window.prompt('Motivo de cancelación de la solicitud')
    if (!reason?.trim()) return
    if (!window.confirm('¿Cancelar toda la solicitud?')) return

    await run(async () => {
      const { error } = await supabase.rpc(
        'cancelar_solicitud_administrativa',
        {
          p_solicitud_id: detail.id,
          p_version: detail.version,
          p_motivo: reason.trim(),
        }
      )
      if (error) throw error
    }, 'Solicitud cancelada.')
  }

  async function cancelReservation(r: Reserva) {
    const reason = window.prompt('Motivo de cancelación')

    if (!reason?.trim()) return

    if (!window.confirm(
      '¿Confirmas la cancelación de esta reserva?'
    )) return

    await run(async () => {
      const { error } = await supabase.rpc(
        'cancelar_reserva',
        {
          p_solicitud_id: detail.id,
          p_reserva_id: r.id,
          p_version: detail.version,
          p_motivo: reason.trim(),
        },
      )
      if (error) throw error
    }, 'Reserva cancelada.')
  }

  return (
    <div className="space-y-6">
      <Link
        to="/gestion"
        className="inline-flex items-center gap-2 ot-muted text-sm"
      >
        <ArrowLeft size={16} />
        Volver a la bandeja
      </Link>

      <header className="flex flex-wrap justify-between gap-4">
        <div>
          <p className="ot-muted text-sm">
            Solicitud #{detail.consecutivo}
          </p>
          <h1 className="text-2xl font-semibold">
            {detail.proyecto.nombre}
          </h1>
          <p className="ot-muted text-sm">
            {detail.proyecto.codigo}
          </p>
        </div>
        <StatusBadge estado={detail.estado} />
      </header>

      <section className="ot-card p-5 space-y-4">
        <h2 className="font-semibold">Progreso de gestión</h2>

        <div className="flex justify-between text-sm">
          <span className="ot-muted">
            Servicios gestionados
          </span>
          <span>
            {progress.data?.servicios_gestionados ?? '—'}
            {' / '}
            {progress.data?.total_servicios ?? '—'}
          </span>
        </div>

        <div
          className="h-2 rounded-full overflow-hidden"
          style={{ background: 'var(--line)' }}
        >
          <div
            className="h-full rounded-full"
            style={{
              background: 'var(--good)',
              width: `${progress.data?.porcentaje ?? 0}%`,
            }}
          />
        </div>

        {detail.estado === 'pendiente' && (
          <button
            className={primaryClass}
            style={{ background: 'var(--accent)' }}
            disabled={busy}
            onClick={() => void run(async () => {
              const { error } = await supabase.rpc(
                'tomar_solicitud',
                {
                  p_solicitud_id: detail.id,
                  p_version: detail.version,
                },
              )
              if (error) throw error
            }, 'Gestión iniciada.')}
          >
            Iniciar gestión
          </button>
        )}

        <div className="border-t pt-4"
          style={{ borderColor: 'var(--line)' }}>
          <p className="ot-muted text-xs mb-2">Viajeros</p>
          <div className="flex flex-wrap gap-2">
            {detail.viajeros.map(v => (
              <span
                key={v.solicitud_viajero_id}
                className="rounded-full border px-3 py-1 text-sm"
                style={{ borderColor: 'var(--line)' }}
              >
                {v.nombre}
              </span>
            ))}
          </div>
        </div>

        {detail.modalidad_movilidad && (
          <p className="ot-muted text-sm">
            Movilidad: {
              detail.modalidad_movilidad === 'autogestionada'
                ? 'Uber / Cabify'
                : detail.modalidad_movilidad === 'mixta'
                  ? 'Uber / Cabify y conductor'
                  : 'Conductor coordinado por Oval'
            }
          </p>
        )}
      </section>

      {(['vuelo', 'hotel', 'traslado'] as Tipo[]).map(tipo => {
        const services = active.filter(s => s.tipo === tipo)
        const Icon = icons[tipo]

        if (!services.length) return null

        const hasPending = pending.some(a =>
          services.some(s => s.id === a.servicio_id)
        )

        return (
          <section key={tipo} className="space-y-3">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <h2 className="flex items-center gap-2 font-semibold">
                <Icon size={20} />
                {labels[tipo]}
              </h2>

              {detail.estado === 'en_gestion' && hasPending && (
                <button
                  className={primaryClass}
                  style={{ background: 'var(--accent)' }}
                  disabled={busy}
                  onClick={() => openReservation(tipo)}
                >
                  Registrar reserva
                </button>
              )}
            </div>

            {services.map(s => {
              const assignments = detail.asignaciones.filter(
                a => a.servicio_id === s.id
              )

              const hasReservation = assignments.some(
                a => covered.has(key(a))
              )

              return (
                <article key={s.id}
                  className="ot-card p-5 space-y-4">
                  <div className="flex justify-between gap-3">
                    <div>
                      <h3 className="font-semibold">{title(s)}</h3>
                      <p className="ot-muted text-sm">
                        {txt(s.fecha_inicio)}
                        {s.fecha_fin
                          ? ` — ${txt(s.fecha_fin)}`
                          : ''}
                      </p>
                    </div>

                    {canEdit && !hasReservation && (
                      <button
                        type="button"
                        disabled={busy}
                        className="text-xs"
                        style={{ color: 'var(--bad)' }}
                        onClick={() => void cancelService(s)}
                      >
                        Cancelar servicio
                      </button>
                    )}

                    {canEdit && !hasReservation && (
                      <button
                        className={buttonClass}
                        style={{ borderColor: 'var(--line)' }}
                        disabled={busy}
                        onClick={() => editService(s)}
                      >
                        Datos definitivos
                      </button>
                    )}
                  </div>

                  {tipo === 'vuelo' && (
                    Boolean(s.numero_vuelo_sugerido) ||
                    Boolean(s.franja_horaria_preferida)
                  ) && (
                    <div
                      className="rounded-lg border p-3 space-y-1 text-sm"
                      style={{
                        borderColor: 'var(--line)',
                        background: 'var(--surface)',
                      }}
                    >
                      <div className="font-semibold">
                        Preferencias del consultor
                      </div>

                      {Boolean(s.franja_horaria_preferida) && (
                        <div>
                          <span className="ot-muted">
                            Horario preferido:{' '}
                          </span>
                          {formatFlightPreference(
                            txt(s.franja_horaria_preferida)
                          )}
                        </div>
                      )}

                      {Boolean(s.numero_vuelo_sugerido) && (
                        <div>
                          <span className="ot-muted">
                            Vuelo sugerido:{' '}
                          </span>
                          {txt(s.numero_vuelo_sugerido)}
                        </div>
                      )}
                    </div>
                  )}

                  <div className="grid sm:grid-cols-2 gap-2">
                    {campos[tipo].filter(([field]) =>
                      Boolean(s[field])
                    ).map(([field, label]) => (
                      <div key={field} className="text-sm">
                        <span className="ot-muted">{label}: </span>
                        {txt(s[field])}
                      </div>
                    ))}
                  </div>

                  <div className="space-y-2 border-t pt-3"
                    style={{ borderColor: 'var(--line)' }}>
                    {assignments.map(a => (
                      <div key={key(a)}
                        className="flex justify-between gap-3 text-sm">
                        <div>
                          <p>{travelerName(a)}</p>

                          {tipo === 'vuelo' && (
                            <p className="ot-muted text-xs">
                              {[
                                a.equipaje_mochila && 'Artículo personal',
                                a.equipaje_10kg && '10 kg',
                                a.equipaje_15kg && '15 kg',
                                a.equipaje_23kg && '23 kg',
                                a.preferencia_asiento,
                              ].filter(Boolean).join(' · ')}
                            </p>
                          )}
                        </div>

                        <span style={{
                          color: covered.has(key(a))
                            ? 'var(--good)'
                            : 'var(--warn)',
                        }}>
                          {covered.has(key(a))
                            ? 'Reservado'
                            : 'Pendiente'}
                        </span>
                      </div>
                    ))}
                  </div>
                </article>
              )
            })}
          </section>
        )
      })}

      <section className="space-y-3">
        <h2 className="font-semibold">Reservas registradas</h2>

        {!detail.reservas.length && (
          <p className="ot-muted text-sm">
            Todavía no hay reservas.
          </p>
        )}

        {detail.reservas.map(r => (
          <article key={r.id}
            className="ot-card p-5 space-y-3">
            <div className="flex justify-between gap-3">
              <div>
                <p className="font-semibold">
                  {labels[r.tipo]} · {r.proveedor || 'Conductor'}
                </p>
                <p className="ot-muted text-sm">
                  {r.localizador || 'Sin localizador'}
                  {' · '}{r.fecha_reserva}
                </p>
              </div>
              <span className="text-sm">
                {r.cancelada ? 'Cancelada' : 'Activa'}
              </span>
            </div>

            <p className="ot-muted text-sm">
              {r.viajeros.length} asignaciones ·
              {' '}{r.cantidad_adjuntos} adjuntos
            </p>

            {r.instrucciones && (
              <p className="text-sm">{r.instrucciones}</p>
            )}

            <ReservaOperaciones
              reservaId={r.id}
              version={detail.version}
              tipo={r.tipo}
              cancelada={r.cancelada}
            />

            {canEdit && !r.cancelada && (
              <button
                className="text-sm"
                style={{ color: 'var(--bad)' }}
                disabled={busy}
                onClick={() => void cancelReservation(r)}
              >
                Cancelar reserva
              </button>
            )}
          </article>
        ))}
      </section>

      {['pendiente', 'en_gestion', 'confirmada'].includes(detail.estado) && (
        <section className="ot-card p-4 flex flex-wrap items-center justify-between gap-3">
          <div>
            <p className="text-sm font-medium">Cancelación de solicitud</p>
            <p className="ot-muted text-xs">
              Sujeta a las validaciones del backend.
            </p>
          </div>
          <button
            type="button"
            disabled={busy}
            className="text-sm"
            style={{ color: 'var(--bad)' }}
            onClick={() => void cancelRequest()}
          >
            Cancelar solicitud
          </button>
        </section>
      )}

      <details className="ot-card p-5">
        <summary className="cursor-pointer font-semibold">
          Historial de gestión
        </summary>
        <div className="space-y-4 mt-4">
          {detail.historial.map((h, i) => (
            <div key={`${h.created_at}-${i}`}>
              <p className="text-sm">{h.descripcion}</p>
              <p className="ot-muted text-xs">
                {new Date(h.created_at).toLocaleString('es-CO')}
              </p>
            </div>
          ))}
        </div>
      </details>

      {editing && (
        <div className="fixed inset-0 z-50 overflow-y-auto p-4"
          style={{ background: 'rgba(0,0,0,.65)' }}>
          <section
            role="dialog"
            aria-modal="true"
            aria-label="Datos definitivos"
            className="ot-card max-w-2xl mx-auto my-8 p-6 space-y-5"
            style={{ background: 'var(--surface)' }}
          >
            <h2 className="text-lg font-semibold">
              Datos definitivos · {labels[editing.tipo]}
            </h2>

            <div className="grid sm:grid-cols-2 gap-4">
              {campos[editing.tipo].map(([field, label, type]) => (
                <Field
                  key={field}
                  label={label}
                  type={type}
                  value={values[field] || ''}
                  onChange={value =>
                    setValues(v => ({ ...v, [field]: value }))
                  }
                />
              ))}
            </div>

            <Field
              label="Motivo de actualización"
              value={motivo}
              onChange={setMotivo}
            />

            <div className="flex justify-end gap-3">
              <button
                disabled={busy}
                onClick={() => setEditing(null)}
              >
                Cancelar
              </button>
              <button
                className={primaryClass}
                style={{ background: 'var(--accent)' }}
                disabled={busy || !motivo.trim()}
                onClick={() => void saveService()}
              >
                Guardar datos
              </button>
            </div>
          </section>
        </div>
      )}

      {reservationType && (
        <div className="fixed inset-0 z-50 overflow-y-auto p-4"
          style={{ background: 'rgba(0,0,0,.65)' }}>
          <section
            role="dialog"
            aria-modal="true"
            aria-label="Registrar reserva"
            className="ot-card max-w-2xl mx-auto my-8 p-6 space-y-5"
            style={{ background: 'var(--surface)' }}
          >
            <h2 className="text-lg font-semibold">
              Registrar reserva · {labels[reservationType]}
            </h2>

            <p className="ot-muted text-sm">
              Selecciona los servicios y viajeros cubiertos
              por esta misma reserva.
            </p>

            {active.filter(s =>
              s.tipo === reservationType
            ).map(s => (
              <div key={s.id} className="border rounded-lg p-3 space-y-3"
                style={{ borderColor: 'var(--line)' }}>
                <p className="font-medium text-sm">{title(s)}</p>
                <p className="ot-muted text-xs">{txt(s.fecha_inicio)}</p>

                {pending.filter(a =>
                  a.servicio_id === s.id
                ).map(a => (
                  <div key={key(a)} className="space-y-2">
                    <label className="flex gap-2 items-center text-sm">
                      <input
                        type="checkbox"
                        checked={selected.includes(key(a))}
                        onChange={e => setSelected(old =>
                          e.target.checked
                            ? [...old, key(a)]
                            : old.filter(k => k !== key(a))
                        )}
                      />
                      {travelerName(a)}
                    </label>

                    {reservationType === 'vuelo' &&
                      selected.includes(key(a)) && (
                        <Field
                          label="Asiento asignado (opcional)"
                          value={seats[key(a)] || ''}
                          onChange={value => setSeats(old => ({
                            ...old,
                            [key(a)]: value,
                          }))}
                        />
                      )}
                  </div>
                ))}
              </div>
            ))}

            <div className="grid sm:grid-cols-2 gap-4">
              <Field
                label={
                  reservationType === 'vuelo'
                    ? 'Aerolínea'
                    : reservationType === 'hotel'
                      ? 'Nombre del hotel'
                      : 'Conductor o empresa de transporte'
                }
                placeholder={
                  reservationType === 'vuelo'
                    ? 'Ej. Avianca'
                    : reservationType === 'hotel'
                      ? 'Ej. Hilton'
                      : 'Nombre del conductor o empresa'
                }
                value={provider}
                onChange={setProvider}
              />

              {reservationType !== 'traslado' && (
                <Field
                  label={
                    reservationType === 'vuelo'
                      ? 'Código de reserva'
                      : 'Número de reserva'
                  }
                  placeholder={
                    reservationType === 'vuelo'
                      ? 'Ej. ABC123'
                      : 'Ej. 123456789'
                  }
                  value={locator}
                  onChange={setLocator}
                />
              )}

              <Field
                label="Fecha de reserva"
                type="date"
                value={date}
                onChange={setDate}
              />

              {reservationType !== 'traslado' && (
                <Field
                  label="Costo total de la reserva (COP)"
                  type="number"
                  value={cost}
                  onChange={setCost}
                />
              )}
            </div>

            {reservationType !== 'traslado' && (
              <label className="flex items-center gap-2 text-sm">
                <input
                  type="checkbox"
                  checked={corporate}
                  onChange={e => setCorporate(e.target.checked)}
                />
                Tarifa corporativa
              </label>
            )}

            <label className="block space-y-2">
              <span className="text-sm">
                Instrucciones {
                  reservationType === 'traslado'
                    ? '(obligatorias)'
                    : '(opcionales)'
                }
              </span>
              <textarea
                className={inputClass}
                style={{ borderColor: 'var(--line)' }}
                rows={3}
                value={instructions}
                onChange={e => setInstructions(e.target.value)}
              />
            </label>

            <div className="flex justify-end gap-3">
              <button
                disabled={busy}
                onClick={() => setReservationType(null)}
              >
                Cancelar
              </button>
              <button
                className={primaryClass}
                style={{ background: 'var(--accent)' }}
                disabled={busy || !selected.length}
                onClick={() => void saveReservation()}
              >
                {busy ? 'Registrando...' : 'Confirmar reserva'}
              </button>
            </div>
          </section>
        </div>
      )}
    </div>
  )
}
