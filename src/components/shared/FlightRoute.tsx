import { Plane } from 'lucide-react'
import { cityIata } from '../../config/travel-catalogs'

type FlightRouteProps = {
  origin: string
  destination: string
  originAirport?: string
  destinationAirport?: string
}

function RouteCity({
  city,
  airport,
  end = false,
}: {
  city: string
  airport?: string
  end?: boolean
}) {
  const explicit = airport?.trim().toUpperCase()
  const code = explicit && /^[A-Z]{3}$/.test(explicit)
    ? explicit
    : cityIata(city)

  return (
    <div className={`min-w-0 ${end ? 'text-right' : ''}`}>
      {code && (
        <div className="ot-flight-code">{code}</div>
      )}
      <div className="ot-flight-city">{city}</div>
    </div>
  )
}

export function FlightRoute({
  origin,
  destination,
  originAirport,
  destinationAirport,
}: FlightRouteProps) {
  return (
    <div className="ot-flight-route">
      <RouteCity city={origin} airport={originAirport} />

      <div className="ot-itinerary-path" aria-hidden="true">
        <span />
        <Plane size={20} />
        <span />
      </div>

      <RouteCity
        city={destination}
        airport={destinationAirport}
        end
      />
    </div>
  )
}
