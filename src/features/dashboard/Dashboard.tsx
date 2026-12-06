import { DeleteDraftButton } from '../viajes/DeleteDraftButton'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import {
  Plane, Plus, Clock, FileText,
  ArrowRight, CalendarDays, Briefcase,
  ClipboardList, AlertCircle,
} from 'lucide-react'
import { supabase } from '../../lib/supabase'
import { travelService } from '../../services/travel.service'
import { formatDate } from '../../lib/utils'
import { canManage } from '../../config/navigation'
import { StatusBadge } from '../../components/ui/StatusBadge'
import { QueryError } from '../../components/ui/QueryError'
import { record } from '../viajes/trip-detail'
import { TripItineraryCard } from '../viajes/TripItineraryCard'
import type { CorporateUser } from '../auth/auth.types'
import type { Viaje } from '../../services/travel.service'
import type { LucideIcon } from 'lucide-react'

async function listAllTrips(
  estado: Viaje['estado'],
) {
  const trips: Viaje[] = []
  const pageSize = 100
  let offset = 0

  while (true) {
    const page = await travelService.listarViajes(
      '', estado, pageSize, offset,
    )

    trips.push(...page)

    if (page.length < pageSize) break

    offset += page.length
  }

  return trips
}

function Metric({
  label,
  value,
  icon: Icon,
  to,
}: {
  label: string
  value: unknown
  icon: LucideIcon
  to: string
}) {
  return (
    <Link
      to={to}
      className="ot-dashboard-metric"
    >
      <div className="flex items-center justify-between gap-2">
        <span className="ot-muted text-xs">{label}</span>
        <Icon size={18} style={{ color: 'var(--accent)' }} />
      </div>

      <div className="text-2xl font-semibold mt-1 tabular-nums">
        {typeof value === 'number' ? value : '—'}
      </div>
    </Link>
  )
}

function TripRow({
  trip,
  draft = false,
}: {
  trip: Viaje
  draft?: boolean
}) {
  return (
    <div>
    <Link
      to={draft
        ? `/solicitudes/${trip.solicitud_id}/editar`
        : `/viajes/${trip.solicitud_id}`
      }
      className="flex items-center gap-3 py-4 border-b last:border-b-0"
      style={{ borderColor: 'var(--line)' }}
    >
      <div
        className="p-3 rounded-lg shrink-0"
        style={{
          background: 'var(--accent-soft)',
          color: 'var(--accent)',
        }}
      >
        {draft ? <FileText size={20} /> : <Plane size={20} />}
      </div>

      <div className="flex-1 min-w-0 space-y-1">
        <div className="font-semibold">
          {trip.ciudad_origen && trip.ciudad_destino
            ? `${trip.ciudad_origen} → ${trip.ciudad_destino}`
            : 'Itinerario por definir'}
        </div>

        <div className="ot-muted text-xs truncate">
          {trip.codigo_proyecto} · {trip.nombre_proyecto}
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <StatusBadge estado={trip.estado} />
          {trip.primera_fecha && (
            <span className="ot-muted text-xs">
              {formatDate(trip.primera_fecha)}
            </span>
          )}
        </div>
      </div>

      <ArrowRight size={17} className="ot-muted shrink-0" />
    </Link>
      {draft && trip.soy_solicitante && (
        <div className="flex justify-end">
          <DeleteDraftButton id={trip.solicitud_id} />
        </div>
      )}
    </div>
  )
}

export function Dashboard({
  user,
}: {
  user: CorporateUser
}) {
  const management = canManage(user.rol)

  const firstName = user.nombre.trim().split(/\s+/)[0]


  const personal = useQuery({
    queryKey: ['dashboard-personal', user.usuario_id],
    queryFn: () => travelService.resumen(),
  })

  const admin = useQuery({
    queryKey: ['dashboard-admin', user.usuario_id],
    enabled: management,
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'resumen_operativo_admin',
      )
      if (error) throw error
      return data
    },
  })

  const drafts = useQuery({
    queryKey: ['my-trips', user.usuario_id, 'dashboard-drafts'],
    queryFn: () =>
      travelService.listarViajes('', 'borrador', 5, 0),
  })

  const active = useQuery({
    queryKey: ['my-trips', user.usuario_id, 'dashboard-active'],
    queryFn: async () => {
      const [pending, managing] = await Promise.all([
        travelService.listarViajes('', 'pendiente', 5, 0),
        travelService.listarViajes('', 'en_gestion', 5, 0),
      ])

      return [...pending, ...managing].sort(
        (a, b) => b.updated_at.localeCompare(a.updated_at),
      )
    },
  })

  const confirmed = useQuery({
    queryKey: ['my-trips', user.usuario_id, 'dashboard-confirmed'],
    queryFn: () => listAllTrips('confirmada'),
  })

  const today = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Bogota',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date())

  const upcoming = (confirmed.data ?? [])
    .filter(v => v.ultima_fecha && v.ultima_fecha >= today)
    .sort((a, b) =>
      (a.primera_fecha ?? '').localeCompare(
        b.primera_fecha ?? '',
      ),
    )
    .slice(0, 3)

  const activeTrips = (active.data ?? [])
    .filter(v =>
      v.estado === 'pendiente' ||
      v.estado === 'en_gestion',
    )
    .slice(0, 5)

  const p = record(personal.data)
  const a = record(admin.data)

  return (
    <div className="space-y-6">
      <header className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <div className="ot-kicker">Oval Mobility</div>
          <h1 className="mt-2">
            {firstName ? `¡Hola, ${firstName}!` : '¡Bienvenido!'}
          </h1>
          <p className="ot-muted mt-1">
            Tu próximo destino comienza aquí.
          </p>
        </div>

        <Link
          to="/solicitudes/nueva"
          className="ot-btn primary w-full sm:w-auto"
        >
          <Plus size={18} />
          Nueva solicitud
        </Link>
      </header>

      {management && (
        <section className="space-y-3">
          <div className="flex items-center justify-between">
            <h2>Gestión operativa</h2>
            <Link to="/gestion" className="ot-link text-sm">
              Ir a la bandeja
            </Link>
          </div>

          {admin.isError ? (
            <QueryError retry={() => void admin.refetch()} />
          ) : (
            <div className="ot-card grid grid-cols-2 xl:grid-cols-4 gap-2">
              <Metric label="Pendientes"
                value={a.pendientes}
                icon={ClipboardList} to="/gestion" />
              <Metric label="En gestión"
                value={a.en_gestion}
                icon={Briefcase} to="/gestion" />
              <Metric label="Sin asignar"
                value={a.sin_asignar}
                icon={Clock} to="/gestion" />
              <Metric label="Requieren atención"
                value={a.requieren_atencion}
                icon={AlertCircle} to="/gestion" />
            </div>
          )}
        </section>
      )}

      <section className="ot-card space-y-3">
        <h2>Mis solicitudes activas</h2>

        {active.isPending && (
          <p className="ot-muted">Cargando solicitudes...</p>
        )}

        {active.isError && (
          <QueryError retry={() => void active.refetch()} />
        )}

        {active.isSuccess && activeTrips.length === 0 && (
          <p className="ot-muted py-4">
            No hay solicitudes pendientes o en gestión
            en los registros recientes.
          </p>
        )}

        {activeTrips.map(trip => (
          <TripRow key={trip.solicitud_id} trip={trip} />
        ))}

        <Link to="/viajes" className="ot-link text-sm">
          Consultar historial
        </Link>
      </section>

      <div className="grid lg:grid-cols-[1.2fr_1fr] gap-5">
        <section className="ot-card space-y-3">
          <div className="flex items-center gap-2">
            <CalendarDays size={20} />
            <h2>Próximos viajes</h2>
          </div>

          {confirmed.isPending && (
            <p className="ot-muted">Cargando viajes...</p>
          )}

          {confirmed.isError && (
            <QueryError retry={() => void confirmed.refetch()} />
          )}

          {confirmed.isSuccess && upcoming.length === 0 && (
            <div className="py-4 text-center">
              <Plane size={24} className="mx-auto ot-muted mb-2" />
              <p>No hay próximos viajes confirmados.</p>
              <p className="ot-muted text-xs mt-2">
                Tus itinerarios confirmados aparecerán aquí.
              </p>
            </div>
          )}

          <div className="grid gap-4">
            {upcoming.map(trip => (
              <TripItineraryCard
                key={trip.solicitud_id}
                trip={trip}
              />
            ))}
          </div>

          <Link to="/viajes" className="ot-link text-sm">
            Ver todos mis viajes
          </Link>
        </section>

        <section className="ot-card space-y-3">
          <div className="flex items-center gap-2">
            <FileText size={20} />
            <h2>Continuar borradores</h2>
          </div>

          {drafts.isPending && (
            <p className="ot-muted">Cargando borradores...</p>
          )}

          {drafts.isError && (
            <QueryError retry={() => void drafts.refetch()} />
          )}

          {drafts.isSuccess && drafts.data.length === 0 && (
            <div className="py-4 text-center">
              <FileText size={24} className="mx-auto ot-muted mb-2" />
              <p>No tienes borradores pendientes.</p>
              <Link
                to="/solicitudes/nueva"
                className="ot-link text-sm inline-block mt-3"
              >
                Crear solicitud
              </Link>
            </div>
          )}

          {(drafts.data ?? []).map(trip => (
            <TripRow
              key={trip.solicitud_id}
              trip={trip}
              draft
            />
          ))}
        </section>
      </div>


      <section className="space-y-3">
        <h2>Resumen personal</h2>

        {personal.isError ? (
          <QueryError retry={() => void personal.refetch()} />
        ) : (
          <div className="ot-card grid grid-cols-2 xl:grid-cols-4 gap-2">
            <Metric label="Próximos viajes"
              value={p.viajes_proximos}
              icon={Plane} to="/viajes" />
            <Metric label="Pendientes"
              value={p.pendientes}
              icon={Clock} to="/viajes" />
            <Metric label="En gestión"
              value={p.en_gestion}
              icon={Briefcase} to="/viajes" />
            <Metric label="Borradores"
              value={p.borradores}
              icon={FileText} to="/viajes" />
          </div>
        )}
      </section>

    </div>
  )
}
