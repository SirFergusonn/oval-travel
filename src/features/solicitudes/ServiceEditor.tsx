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
  index: number
  onChange: (value: Servicio) => void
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
  index,
  onChange,
  onRemove,
}: Props) {
  const Icon = icons[s.tipo]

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
    return (
      <Field
        label={label}
        type={type}
        value={s[key]}
        onChange={e => update(key, e.target.value)}
      />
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
    <section className="ot-card space-y-5">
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
          <h3>{labels[s.tipo]} {index + 1}</h3>
        </div>

        <Button
          onClick={onRemove}
          aria-label={`Eliminar ${labels[s.tipo]}`}
        >
          <Trash2 size={16} />
        </Button>
      </header>

      {s.tipo === 'vuelo' && (
        <>
          <div className="grid sm:grid-cols-2 gap-4">
            {textField('ciudad_origen', 'Ciudad de origen')}
            {textField('ciudad_destino', 'Ciudad de destino')}
            {textField('pais_origen', 'País de origen')}
            {textField('pais_destino', 'País de destino')}
            {textField('aeropuerto_origen', 'Aeropuerto de origen (IATA)')}
            {textField('aeropuerto_destino', 'Aeropuerto de destino (IATA)')}
            {textField('fecha_inicio', 'Fecha de salida', 'date')}
            {textField('fecha_fin', 'Fecha de llegada', 'date')}
            {textField('hora_inicio', 'Hora de salida', 'time')}
            {textField('hora_fin', 'Hora de llegada', 'time')}
            {textField('zona_horaria_inicio', 'Zona horaria de salida')}
            {textField('zona_horaria_fin', 'Zona horaria de llegada')}
            {textField('aerolinea', 'Aerolínea preferida')}
            {textField('numero_vuelo', 'Número de vuelo (opcional)')}
          </div>

          <label className="block space-y-1">
            <span>Franja horaria preferida</span>
            <input
              className="ot-input"
              value={s.franja_horaria_preferida}
              placeholder="Ej. En la mañana"
              onChange={e =>
                update('franja_horaria_preferida', e.target.value)
              }
            />
          </label>
        </>
      )}

      {s.tipo === 'hotel' && (
        <>
          <div className="grid sm:grid-cols-2 gap-4">
            {textField('ciudad_destino', 'Ciudad')}
            {textField('pais_destino', 'País')}
            {textField('nombre_hotel', 'Hotel preferido')}
            {textField('direccion_hotel', 'Dirección')}
            {textField('fecha_inicio', 'Entrada', 'date')}
            {textField('fecha_fin', 'Salida', 'date')}
            {textField('tipo_habitacion', 'Tipo de habitación')}
            {textField('cantidad_habitaciones', 'Cantidad de habitaciones', 'number')}
            {textField('servicios_hotel', 'Servicios requeridos')}
            {textField('preferencia_hotel', 'Preferencias de alojamiento')}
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
          {textField('ciudad_origen', 'Ciudad de recogida')}
          {textField('ciudad_destino', 'Ciudad de destino')}
          {textField('sentido_traslado', 'Sentido del traslado')}
          {textField('tipo_transporte', 'Tipo de transporte')}
          {textField('fecha_inicio', 'Fecha de recogida', 'date')}
          {textField('hora_inicio', 'Hora de recogida', 'time')}
          {textField('zona_horaria_inicio', 'Zona horaria')}
          {textField('direccion_recogida', 'Dirección de recogida')}
          {textField('direccion_destino', 'Dirección de destino')}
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
                <>
                  <div className="grid sm:grid-cols-2 gap-3">
                    {EQUIPAJES.map(eq => (
                      <label
                        key={eq.key}
                        className="space-y-1 block"
                      >
                        <span className="text-xs">{eq.label}</span>
                        <select
                          className="ot-input"
                          value={
                            a[eq.key] === undefined
                              ? 'perfil'
                              : String(a[eq.key])
                          }
                          onChange={e =>
                            updateAssignment(v.empleado_id, {
                              [eq.key]:
                                e.target.value === 'perfil'
                                  ? undefined
                                  : e.target.value === 'true',
                            })
                          }
                        >
                          <option value="perfil">Según perfil</option>
                          <option value="true">Incluir</option>
                          <option value="false">No incluir</option>
                        </select>
                      </label>
                    ))}
                  </div>

                  <label className="block space-y-1">
                    <span>Preferencia de asiento</span>
                    <select
                      className="ot-input"
                      value={a.preferencia_asiento ?? ''}
                      onChange={e =>
                        updateAssignment(v.empleado_id, {
                          preferencia_asiento:
                            e.target.value || undefined,
                        })
                      }
                    >
                      <option value="">Según perfil</option>
                      {PREFERENCIAS_ASIENTO.map(p => (
                        <option key={p.value} value={p.value}>
                          {p.label}
                        </option>
                      ))}
                    </select>
                  </label>
                </>
              )}

              {a && (
                <Field
                  label="Observaciones individuales"
                  value={a.observaciones}
                  onChange={e =>
                    updateAssignment(v.empleado_id, {
                      observaciones: e.target.value,
                    })
                  }
                />
              )}
            </div>
          )
        })}
      </div>

      <label className="block space-y-1">
        <span>Observaciones del servicio</span>
        <textarea
          className="ot-input min-h-20"
          value={s.observaciones}
          onChange={e => update('observaciones', e.target.value)}
        />
      </label>
    </section>
  )
}
