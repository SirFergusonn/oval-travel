import { createId } from '../../lib/utils'
import { useRef, useState } from 'react'
import {
  useQuery,
  useMutation,
  useQueryClient,
} from '@tanstack/react-query'
import {
  Link,
  useParams,
  useNavigate,
} from 'react-router-dom'
import {
  ArrowLeft, Copy, XCircle,
  Users, Ticket, Plane,
} from 'lucide-react'
import { toast } from 'sonner'
import { Button } from '../../components/ui/Button'
import { PageHeader } from '../../components/ui/PageHeader'
import { StatusBadge } from '../../components/ui/StatusBadge'
import { QueryError } from '../../components/ui/QueryError'
import { EmptyState } from '../../components/ui/EmptyState'
import { travelService } from '../../services/travel.service'
import { TripServiceCard } from './TripServiceCard'
import {
  record,
  records,
  text,
  estadoValido,
  errorMessage,
} from './trip-detail'
import type { CorporateUser } from '../auth/auth.types'

export function TripDetailPage({
  user,
}: {
  user: CorporateUser
}) {
  const { id = '' } = useParams()
  const navigate = useNavigate()
  const queryClient = useQueryClient()

  const duplicateKey = useRef(createId())

  const [cancelOpen, setCancelOpen] = useState(false)
  const [duplicateOpen, setDuplicateOpen] = useState(false)
  const [reason, setReason] = useState('')

  const detail = useQuery({
    queryKey: ['trip-detail', user.usuario_id, id],
    queryFn: () => travelService.detalle(id),
    enabled: !!id,
  })

  const d = record(detail.data)
  const estado = d.estado
  const version = typeof d.version === 'number'
    ? d.version
    : null

  const owner = d.soy_solicitante === true
  const canCancel = owner &&
    estado === 'pendiente'

  const travelers = records(d.viajeros)
  const services = records(d.servicios)
  const project = record(d.proyecto)

  const reservations = useQuery({
    queryKey: ['my-reservations', user.usuario_id, id],
    queryFn: () => travelService.reservas(id),
    enabled: detail.isSuccess &&
      estadoValido(estado) &&
      estado !== 'borrador',
  })

  const bookings = records(reservations.data)

  async function refresh() {
    await Promise.all([
      queryClient.invalidateQueries({
        queryKey: ['trip-detail', user.usuario_id, id],
      }),
      queryClient.invalidateQueries({
        queryKey: ['my-trips', user.usuario_id],
      }),
      queryClient.invalidateQueries({
        queryKey: ['dashboard-personal', user.usuario_id],
      }),
      queryClient.invalidateQueries({
        queryKey: ['my-reservations', user.usuario_id, id],
      }),
    ])
  }

  const duplicate = useMutation({
    mutationFn: () =>
      travelService.duplicar(id, duplicateKey.current),

    onSuccess: async result => {
      if (!result) {
        toast.error('No se recibió el nuevo borrador.')
        return
      }

      await refresh()
      setDuplicateOpen(false)
      duplicateKey.current = createId()

      toast.success('Se creó una copia como borrador.')
      navigate(`/solicitudes/${result.id}/editar`)
    },

    onError: error => {
      toast.error(errorMessage(error))
    },
  })

  const cancel = useMutation({
    mutationFn: async () => {
      if (!canCancel || version === null) {
        throw new Error('La solicitud no puede cancelarse.')
      }

      if (!reason.trim()) {
        throw new Error('Debes indicar el motivo.')
      }

      return travelService.cancelar(
        id,
        version,
        reason.trim(),
      )
    },

    onSuccess: async () => {
      setCancelOpen(false)
      setReason('')
      await refresh()
      toast.success('Solicitud cancelada.')
    },

    onError: error => {
      toast.error(errorMessage(error))
    },
  })

  const busy = duplicate.isPending || cancel.isPending

  if (detail.isPending) {
    return (
      <div className="ot-card ot-muted">
        Cargando detalle de la solicitud...
      </div>
    )
  }

  if (detail.isError) {
    return (
      <div className="space-y-4">
        <Link to="/viajes" className="ot-link">
          Volver a Mis viajes
        </Link>
        <QueryError retry={() => void detail.refetch()} />
      </div>
    )
  }

  if (!estadoValido(estado)) {
    return (
      <EmptyState
        title="Solicitud no disponible"
        description="No fue posible recuperar un detalle válido."
        action={
          <Link to="/viajes" className="ot-btn">
            Volver a Mis viajes
          </Link>
        }
      />
    )
  }

  return (
    <div className="max-w-6xl mx-auto space-y-5">
      <Link
        to="/viajes"
        className="ot-link inline-flex items-center gap-2"
      >
        <ArrowLeft size={16} />
        Mis viajes
      </Link>

      <PageHeader
        section="Espacio personal / Mis viajes"
        title={estado === 'borrador' ? 'Borrador' : `Solicitud #${text(d.consecutivo, '—')}`}
        description="Información consolidada del viaje."
        actions={<StatusBadge estado={estado} />}
      />

      <section className="ot-card space-y-4">
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div>
            <div className="ot-kicker">Proyecto</div>
            <h2 className="mt-1">
              {text(project.nombre, 'Proyecto por definir')}
            </h2>
            <div className="ot-muted">
              {text(project.codigo)}
            </div>
          </div>

          <div className="flex flex-wrap gap-2">
            {owner && d.puedo_editar === true && (
              <Link
                to={`/solicitudes/${id}/editar`}
                className="ot-btn primary"
              >
                {estado === 'borrador'
                  ? 'Continuar borrador'
                  : 'Editar solicitud'}
              </Link>
            )}

            {owner && (
              <Button
                disabled={busy}
                onClick={() => {
                  setCancelOpen(false)
                  setDuplicateOpen(true)
                }}
              >
                <Copy size={16} />
                Duplicar
              </Button>
            )}

            {canCancel && (
              <Button
                disabled={busy}
                onClick={() => {
                  setDuplicateOpen(false)
                  setCancelOpen(true)
                }}
              >
                <XCircle size={16} />
                Cancelar solicitud
              </Button>
            )}
          </div>
        </div>

        {text(d.comentarios) && (
          <div>
            <div className="ot-muted text-xs">
              Comentarios generales
            </div>
            <p className="mt-1 whitespace-pre-wrap">
              {text(d.comentarios)}
            </p>
          </div>
        )}
      </section>

      {duplicateOpen && (
        <section className="ot-card space-y-4">
          <h3>Duplicar solicitud</h3>

          <p className="ot-muted">
            Se creará un nuevo borrador basado en el itinerario
            solicitado originalmente. Las reservas, costos y
            fechas no se trasladarán al nuevo viaje.
          </p>

          <div className="flex flex-wrap justify-end gap-2">
            <Button
              disabled={busy}
              onClick={() => setDuplicateOpen(false)}
            >
              Volver
            </Button>

            <Button
              variant="primary"
              loading={duplicate.isPending}
              disabled={busy}
              onClick={() => duplicate.mutate()}
            >
              Crear copia
            </Button>
          </div>
        </section>
      )}

      {cancelOpen && (
        <section
          className="ot-card space-y-4"
          style={{ borderColor: 'var(--bad)' }}
        >
          <h3>Cancelar solicitud</h3>

          <p className="ot-muted">
            La solicitud dejará de estar activa.
            Se conservará su historial.
          </p>

          <label className="block space-y-1">
            <span>Motivo de cancelación</span>
            <textarea
              className="ot-input min-h-24"
              value={reason}
              maxLength={1000}
              disabled={busy}
              onChange={e => setReason(e.target.value)}
              placeholder="Describe el motivo..."
            />
          </label>

          <div className="flex flex-wrap justify-end gap-2">
            <Button
              disabled={busy}
              onClick={() => setCancelOpen(false)}
            >
              Volver
            </Button>

            <Button
              loading={cancel.isPending}
              disabled={busy || !reason.trim()}
              onClick={() => cancel.mutate()}
              style={{ color: 'var(--bad)' }}
            >
              Confirmar cancelación
            </Button>
          </div>
        </section>
      )}

      <div className="grid lg:grid-cols-[minmax(0,1fr)_280px] gap-5">
        <div className="space-y-5">
          <div className="flex items-center gap-2">
            <Plane size={20} />
            <h2>Itinerario</h2>
          </div>

          {services.length === 0 && (
            <EmptyState
              title="Itinerario por definir"
              description="Todavía no hay servicios registrados."
            />
          )}

          {services.map((service, i) => (
            <TripServiceCard
              key={text(service.id, String(i))}
              service={{
                ...service,
                asignaciones: records(d.asignaciones)
                  .filter(a => a.servicio_id === service.id)
                  .map(a => ({
                    ...a,
                    nombre: travelers.find(
                      v => v.empleado_id === a.empleado_id,
                    )?.nombre,
                  })),
              }}
            />
          ))}

          {estado !== 'borrador' && (
            <section className="ot-card space-y-4">
              <div className="flex items-center gap-2">
                <Ticket size={20} />
                <h2>Mis reservas</h2>
              </div>

              {reservations.isPending && (
                <p className="ot-muted">Consultando reservas...</p>
              )}

              {reservations.isError && (
                <QueryError
                  retry={() => void reservations.refetch()}
                />
              )}

              {reservations.isSuccess &&
                bookings.length === 0 && (
                  <p className="ot-muted">
                    No tienes reservas personales disponibles
                    para esta solicitud.
                  </p>
                )}

              {bookings.map((r, i) => (
                <div
                  key={`${text(r.reserva_id, 'reserva')}-${i}`}
                  className="rounded-lg border p-4 space-y-2"
                  style={{ borderColor: 'var(--line)' }}
                >
                  <div className="font-semibold capitalize">
                    {text(r.tipo, 'Reserva')}
                  </div>

                  {text(r.proveedor) && (
                    <div>{text(r.proveedor)}</div>
                  )}

                  {text(r.localizador) && (
                    <div
                      className="rounded-lg p-3"
                      style={{ background: 'var(--sunk)' }}
                    >
                      <div className="ot-muted text-xs">
                        Localizador
                      </div>
                      <div className="font-mono font-semibold">
                        {text(r.localizador)}
                      </div>
                    </div>
                  )}

                  {records(r.servicios).map((item, index) => {
                    const service = services.find(
                      candidate =>
                        candidate.id === item.servicio_id,
                    )

                    return (
                      <div
                        key={`${text(item.servicio_id)}-${index}`}
                        className="rounded-lg p-3 space-y-1"
                        style={{ background: 'var(--sunk)' }}
                      >
                        <div className="font-medium capitalize">
                          {text(service?.tipo ?? item.tipo, 'Servicio')}
                        </div>

                        {text(service?.ciudad_origen) && (
                          <div className="text-sm">
                            {text(service?.ciudad_origen)}
                            {' → '}
                            {text(service?.ciudad_destino)}
                          </div>
                        )}

                        {text(item.asiento_asignado) && (
                          <div>
                            Asiento: {text(item.asiento_asignado)}
                          </div>
                        )}

                        {text(item.instrucciones) && (
                          <p className="whitespace-pre-wrap">
                            {text(item.instrucciones)}
                          </p>
                        )}
                      </div>
                    )
                  })}

                  {text(r.instrucciones) && (
                    <p>{text(r.instrucciones)}</p>
                  )}
                </div>
              ))}
            </section>
          )}
        </div>

        <aside className="space-y-4">
          <section className="ot-card space-y-4">
            <div className="flex items-center gap-2">
              <Users size={19} />
              <h3>Viajeros</h3>
            </div>

            {travelers.map((v, i) => (
              <div
                key={text(v.empleado_id, String(i))}
                className="flex items-center gap-3"
              >
                <div
                  className="w-9 h-9 rounded-full flex items-center justify-center text-xs font-semibold shrink-0"
                  style={{
                    background: 'var(--accent-soft)',
                    color: 'var(--accent)',
                  }}
                >
                  {text(v.nombre, 'V')
                    .split(' ')
                    .slice(0, 2)
                    .map(n => n.charAt(0))
                    .join('')}
                </div>

                <div className="text-sm">
                  {text(v.nombre, 'Viajero')}
                  {v.empleado_id === user.empleado_id && (
                    <div className="ot-muted text-xs">Tú</div>
                  )}
                </div>
              </div>
            ))}
          </section>

          <section className="ot-card space-y-2">
            <h3>Estado de la solicitud</h3>
            <StatusBadge estado={estado} />

            <p className="ot-muted text-xs">
              {estado === 'borrador' &&
                'La solicitud aún no ha sido enviada.'}
              {estado === 'pendiente' &&
                'La solicitud está pendiente de gestión.'}
              {estado === 'en_gestion' &&
                'El equipo administrativo está gestionando el viaje.'}
              {estado === 'confirmada' &&
                'El itinerario ha sido confirmado.'}
              {estado === 'cancelada' &&
                'La solicitud ya no está activa.'}
            </p>
          </section>
        </aside>
      </div>
    </div>
  )
}
