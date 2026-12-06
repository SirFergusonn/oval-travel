import { formatFlightPreference } from '../../config/flight-time'
import { FlightRoute } from '../../components/shared/FlightRoute'
import { Plane, Hotel, Car } from 'lucide-react'
import { formatDate } from '../../lib/utils'
import { text, records } from './trip-detail'
import type { JsonRecord } from './trip-detail'

function Detail({
  label,
  value,
}: {
  label: string
  value: string
}) {
  if (!value) return null

  return (
    <div className="min-w-0">
      <div className="ot-muted text-xs mb-1">{label}</div>
      <div className="break-words">{value}</div>
    </div>
  )
}

export function TripServiceCard({
  service: s,
}: {
  service: JsonRecord
}) {
  const tipo = text(s.tipo)
  const Icon = tipo === 'vuelo'
    ? Plane
    : tipo === 'hotel'
      ? Hotel
      : Car

  const title = tipo === 'vuelo'
    ? `${text(s.ciudad_origen, 'Origen')} → ${text(s.ciudad_destino, 'Destino')}`
    : tipo === 'hotel'
      ? text(s.nombre_hotel, text(s.ciudad_destino, 'Alojamiento'))
      : text(s.sentido_traslado, 'Traslado terrestre')

  const assignments = records(s.viajeros ?? s.asignaciones)

  return (
    <article className="ot-card space-y-4">
      <header className="flex items-center gap-3">
        <div
          className="p-3 rounded-lg"
          style={{
            background: 'var(--accent-soft)',
            color: 'var(--accent)',
          }}
        >
          <Icon size={22} />
        </div>

        <div>
          <div className="ot-kicker capitalize">{tipo}</div>
          <h3>{title}</h3>
        </div>
      </header>

      {tipo === 'vuelo' && (
        <>
          <FlightRoute
            origin={text(s.ciudad_origen, 'Origen')}
            destination={text(s.ciudad_destino, 'Destino')}
            originCountry={text(s.pais_origen)}
            destinationCountry={text(s.pais_destino)}
            originAirport={text(s.aeropuerto_origen)}
            destinationAirport={text(s.aeropuerto_destino)}
          />
          <p className="ot-muted text-xs">
            Códigos de referencia o aeropuertos registrados
          </p>
        </>
      )}

      <div className="grid grid-cols-2 sm:grid-cols-3 gap-4">
        {tipo === 'vuelo' && (
          <>
            <Detail
              label="Aeropuerto de origen"
              value={text(s.aeropuerto_origen)}
            />
            <Detail
              label="Aeropuerto de destino"
              value={text(s.aeropuerto_destino)}
            />
            <Detail
              label="Aerolínea"
              value={text(s.aerolinea)}
            />
            <Detail
              label="Número de vuelo"
              value={text(s.numero_vuelo)}
            />
            <Detail
              label="Salida"
              value={text(s.fecha_inicio)
                ? formatDate(text(s.fecha_inicio))
                : ''}
            />
            <Detail
              label="Llegada"
              value={text(s.fecha_fin)
                ? formatDate(text(s.fecha_fin))
                : ''}
            />
            <Detail
              label="Hora de salida"
              value={text(s.hora_inicio)}
            />
            <Detail
              label="Hora de llegada"
              value={text(s.hora_fin)}
            />
            <Detail
              label="Vuelo sugerido"
              value={text(s.numero_vuelo_sugerido)}
            />
            <Detail
              label="Horario preferido"
              value={formatFlightPreference(text(s.franja_horaria_preferida))}
            />
          </>
        )}

        {tipo === 'hotel' && (
          <>
            <Detail
              label="Ciudad"
              value={text(s.ciudad_destino)}
            />
            <Detail
              label="Dirección"
              value={text(s.direccion_hotel)}
            />
            <Detail
              label="Entrada"
              value={text(s.fecha_inicio)
                ? formatDate(text(s.fecha_inicio))
                : ''}
            />
            <Detail
              label="Salida"
              value={text(s.fecha_fin)
                ? formatDate(text(s.fecha_fin))
                : ''}
            />
            <Detail
              label="Habitaciones"
              value={text(s.cantidad_habitaciones)}
            />
            <Detail
              label="Tipo de habitación"
              value={text(s.tipo_habitacion)}
            />
            <Detail
              label="Servicios"
              value={text(s.servicios_hotel)}
            />
            <Detail
              label="Noches"
              value={text(s.noches)}
            />
          </>
        )}

        {tipo === 'traslado' && (
          <>
            <Detail
              label="Fecha"
              value={text(s.fecha_inicio)
                ? formatDate(text(s.fecha_inicio))
                : ''}
            />
            <Detail
              label="Hora de recogida"
              value={text(s.hora_inicio)}
            />
            <Detail
              label="Transporte"
              value={text(s.tipo_transporte)}
            />
            <Detail
              label="Recogida"
              value={text(s.direccion_recogida)}
            />
            <Detail
              label="Destino"
              value={text(s.direccion_destino)}
            />
          </>
        )}
      </div>

      {assignments.length > 0 && (
        <div
          className="border-t pt-3 space-y-2"
          style={{ borderColor: 'var(--line)' }}
        >
          <div className="ot-muted text-xs">
            Asignaciones individuales
          </div>

          {assignments.map((a, i) => {
            const bags = [
              a.equipaje_mochila === true && 'Mochila',
              a.equipaje_10kg === true && '10 kg',
              a.equipaje_15kg === true && '15 kg',
              a.equipaje_23kg === true && '23 kg',
            ].filter(Boolean)

            return (
              <div
                key={text(a.empleado_id, String(i))}
                className="rounded-lg p-3 text-sm"
                style={{ background: 'var(--sunk)' }}
              >
                <div className="font-medium">
                  {text(a.nombre, `Viajero ${i + 1}`)}
                </div>

                {tipo === 'vuelo' && (
                  <div className="ot-muted text-xs mt-1">
                    {bags.length > 0 && (
                      <div>Equipaje: {bags.join(' · ')}</div>
                    )}
                    {text(a.preferencia_asiento) && (
                      <div>
                        Preferencia: {text(a.preferencia_asiento)}
                      </div>
                    )}
                    {text(a.asiento_asignado) && (
                      <div>
                        Asiento confirmado: {text(a.asiento_asignado)}
                      </div>
                    )}
                  </div>
                )}
              </div>
            )
          })}
        </div>
      )}

      {text(s.observaciones) && (
        <div
          className="border-t pt-3"
          style={{ borderColor: 'var(--line)' }}
        >
          <Detail
            label="Observaciones"
            value={text(s.observaciones)}
          />
        </div>
      )}
    </article>
  )
}
