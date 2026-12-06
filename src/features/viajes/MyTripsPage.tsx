import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { Plus, Search } from 'lucide-react'
import { TripItineraryCard } from './TripItineraryCard'
import { PageHeader } from '../../components/ui/PageHeader'
import { EmptyState } from '../../components/ui/EmptyState'
import { QueryError } from '../../components/ui/QueryError'
import { Pagination } from '../../components/ui/Pagination'
import { ESTADOS_SOLICITUD } from '../../config/travel'
import { travelService } from '../../services/travel.service'
import type { EstadoSolicitud } from '../../services/travel.service'
import type { CorporateUser } from '../auth/auth.types'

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
        description="Todos tus itinerarios en un solo lugar."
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
              className="absolute left-3 top-1/2 -translate-y-1/2 ot-muted pointer-events-none"
            />
            <input
              className="ot-input ot-search-input"
              aria-label="Buscar viajes"
              placeholder="Buscar viajes..."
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

        <div className="grid grid-cols-1 xl:grid-cols-2 gap-4">
          {rows.map(trip => (
            <TripItineraryCard
              key={trip.solicitud_id}
              trip={trip}
            />
          ))}
        </div>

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
