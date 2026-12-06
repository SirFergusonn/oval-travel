import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import {
  Plane, Plus, Search, ArrowRight,
  Hotel, Car, Users, CalendarDays,
} from 'lucide-react'
import { PageHeader } from '../../components/ui/PageHeader'
import { StatusBadge } from '../../components/ui/StatusBadge'
import { EmptyState } from '../../components/ui/EmptyState'
import { QueryError } from '../../components/ui/QueryError'
import { Pagination } from '../../components/ui/Pagination'
import { ESTADOS_SOLICITUD } from '../../config/travel'
import { travelService } from '../../services/travel.service'
import type { EstadoSolicitud } from '../../services/travel.service'
import type { CorporateUser } from '../auth/auth.types'
import { formatDate } from '../../lib/utils'

const PAGE_SIZE = 15

export function MyTripsPage({
  user,
}: {
  user: CorporateUser
}) {
  const [search, setSearch] = useState('')
  const [estado, setEstado] = useState<EstadoSolicitud | ''>('')
  const [page, setPage] = useState(0)

  const trips = useQuery({
    queryKey: [
      'my-trips',
      user.usuario_id,
      search,
      estado,
      page,
    ],
    queryFn: () => travelService.listarViajes(
      search,
      estado || undefined,
      PAGE_SIZE,
      page * PAGE_SIZE,
    ),
  })

  const rows = trips.data ?? []

  return (
    <div className="space-y-5">
      <PageHeader
        section="Espacio personal"
        title="Mis viajes"
        description="Consulta y administra tus solicitudes de viaje."
        actions={
          <Link
            to="/solicitudes/nueva"
            className="ot-btn primary"
          >
            <Plus size={17} />
            Nueva solicitud
          </Link>
        }
      />

      <section className="ot-card space-y-4">
        <div className="grid sm:grid-cols-[1fr_220px] gap-3">
          <label className="relative block">
            <Search
              size={17}
              className="absolute left-3 top-3 ot-muted"
            />
            <input
              className="ot-input pl-10"
              aria-label="Buscar viajes"
              placeholder="Buscar proyecto, destino o solicitud..."
              value={search}
              onChange={e => {
                setSearch(e.target.value)
                setPage(0)
              }}
            />
          </label>

          <select
            className="ot-input"
            aria-label="Filtrar por estado"
            value={estado}
            onChange={e => {
              setEstado(e.target.value as EstadoSolicitud | '')
              setPage(0)
            }}
          >
            <option value="">Todos los estados</option>
            {Object.entries(ESTADOS_SOLICITUD).map(([key, item]) => (
              <option key={key} value={key}>
                {item.label}
              </option>
            ))}
          </select>
        </div>

        {trips.isPending && (
          <p className="ot-muted py-8 text-center">
            Cargando viajes...
          </p>
        )}

        {trips.isError && (
          <QueryError retry={() => void trips.refetch()} />
        )}

        {trips.isSuccess && rows.length === 0 && (
          <EmptyState
            title="No hay viajes para mostrar"
            description="Crea una solicitud o modifica los filtros de búsqueda."
            action={
              <Link
                to="/solicitudes/nueva"
                className="ot-btn primary"
              >
                Crear solicitud
              </Link>
            }
          />
        )}

        {rows.map(v => (
          <Link
            key={v.solicitud_id}
            to={`/viajes/${v.solicitud_id}`}
            className="block rounded-lg border p-4 transition-colors hover:border-[var(--accent)]"
            style={{ borderColor: 'var(--line)' }}
          >
            <div className="flex items-start gap-4">
              <div
                className="hidden sm:flex p-3 rounded-lg"
                style={{
                  background: 'var(--accent-soft)',
                  color: 'var(--accent)',
                }}
              >
                <Plane size={22} />
              </div>

              <div className="flex-1 min-w-0 space-y-2">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="ot-kicker">
                    Solicitud #{v.consecutivo}
                  </span>
                  <StatusBadge estado={v.estado} />
                </div>

                <h3>
                  {v.ciudad_origen && v.ciudad_destino
                    ? `${v.ciudad_origen} → ${v.ciudad_destino}`
                    : 'Itinerario por definir'}
                </h3>

                <p className="ot-muted text-sm">
                  {v.codigo_proyecto} — {v.nombre_proyecto}
                </p>

                <div className="flex flex-wrap gap-x-5 gap-y-2 text-xs ot-muted">
                  <span className="inline-flex items-center gap-1.5">
                    <CalendarDays size={14} />
                    {formatDate(v.primera_fecha)}
                  </span>

                  <span className="inline-flex items-center gap-1.5">
                    <Users size={14} />
                    {v.cantidad_viajeros} viajeros
                  </span>

                  {v.tiene_hotel && (
                    <span className="inline-flex items-center gap-1.5">
                      <Hotel size={14} />
                      Hotel
                    </span>
                  )}

                  {v.tiene_traslado && (
                    <span className="inline-flex items-center gap-1.5">
                      <Car size={14} />
                      Traslado
                    </span>
                  )}
                </div>

                <div className="flex flex-wrap gap-2 text-xs">
                  {v.soy_solicitante && (
                    <span className="ot-muted">Solicitante</span>
                  )}
                  {v.soy_viajero && (
                    <span className="ot-muted">Viajero</span>
                  )}
                </div>
              </div>

              <ArrowRight
                size={18}
                className="ot-muted shrink-0 mt-1"
              />
            </div>
          </Link>
        ))}

        {rows.length > 0 && (
          <Pagination
            page={page}
            pageSize={PAGE_SIZE}
            total={rows[0]?.total_resultados ?? 0}
            onChange={setPage}
          />
        )}
      </section>
    </div>
  )
}
