import { DeleteDraftButton } from './DeleteDraftButton'
import { summaryCityIata } from '../../config/travel-catalogs'
import { FlightRoute } from '../../components/shared/FlightRoute'
import { Link } from 'react-router-dom'
import {
  Plane, ArrowRight, CalendarDays,
  Users, Hotel, Car, FileText,
} from 'lucide-react'
import { StatusBadge } from '../../components/ui/StatusBadge'
import { formatDate } from '../../lib/utils'
import type { Viaje } from '../../services/travel.service'

export function TripItineraryCard({ trip }: { trip: Viaje }) {
  const draft = trip.estado === 'borrador'
  const hasRoute = Boolean(
    trip.ciudad_origen && trip.ciudad_destino,
  )

  return (
    <div className="min-w-0">
    <Link
      to={draft
        ? `/solicitudes/${trip.solicitud_id}/editar`
        : `/viajes/${trip.solicitud_id}`}
      className="ot-itinerary"
    >
      <div className="ot-itinerary-top">
        <span className="ot-itinerary-reference">
          {trip.estado === 'borrador'
            ? 'Borrador'
            : `Solicitud #${trip.consecutivo ?? '—'}`}
        </span>
        <StatusBadge estado={trip.estado} />
      </div>

      {hasRoute ? (
        <>
          <FlightRoute
            origin={trip.ciudad_origen || 'Origen'}
            destination={trip.ciudad_destino || 'Destino'}
            originAirport={summaryCityIata(trip.ciudad_origen || '')}
            destinationAirport={summaryCityIata(trip.ciudad_destino || '')}
          />
          <div className="ot-muted text-xs">
            Códigos de referencia
          </div>
        </>
      ) : (
        <div className="flex items-center gap-3 py-4">
          {draft ? <FileText size={22} /> : <Plane size={22} />}
          <h3>Itinerario por definir</h3>
        </div>
      )}

      <div className="ot-itinerary-meta">
        <span>
          <CalendarDays size={16} />
          {trip.primera_fecha
            ? formatDate(trip.primera_fecha)
            : 'Fecha por definir'}
        </span>

        {trip.ultima_fecha &&
          trip.ultima_fecha !== trip.primera_fecha && (
            <span>Hasta {formatDate(trip.ultima_fecha)}</span>
          )}

        <span>
          <Users size={16} />
          {trip.cantidad_viajeros}{' '}
          {trip.cantidad_viajeros === 1 ? 'viajero' : 'viajeros'}
        </span>

        {trip.tiene_hotel && (
          <span><Hotel size={16} /> Hotel</span>
        )}

        {trip.tiene_traslado && (
          <span><Car size={16} /> Traslado</span>
        )}
      </div>

      <div className="ot-itinerary-project">
        <div className="min-w-0">
          <div className="ot-muted text-xs">Proyecto</div>
          <div className="text-sm font-semibold break-words">
            {[trip.codigo_proyecto, trip.nombre_proyecto]
              .filter(Boolean).join(' · ') || 'Por definir'}
          </div>

          <div className="flex flex-wrap gap-2 ot-muted text-xs mt-1">
            {trip.soy_solicitante && <span>Solicitante</span>}
            {trip.soy_viajero && <span>Viajero</span>}
          </div>
        </div>
      </div>

      <div className="ot-itinerary-action">
        {draft ? 'Continuar solicitud' : 'Ver itinerario'}
        <ArrowRight size={17} />
      </div>
    </Link>
      {draft && trip.soy_solicitante && (
        <div className="flex justify-end">
          <DeleteDraftButton id={trip.solicitud_id} />
        </div>
      )}
    </div>
  )
}
