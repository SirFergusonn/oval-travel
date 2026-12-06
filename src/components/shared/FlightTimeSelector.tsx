import { useId, useState } from 'react'
import {
  FLIGHT_HOURS,
  formatFlightHour,
  buildFlightRange,
} from '../../config/flight-time'

interface Props {
  value: string
  onChange: (value: string) => void
}

export function FlightTimeSelector({
  value,
  onChange,
}: Props) {
  const id = useId()
  const initial = value.split(' - ')

  const [mode, setMode] = useState<'specific' | 'range'>(
    initial.length === 2 ? 'range' : 'specific',
  )

  const [from, setFrom] = useState(
    initial.length === 2 ? initial[0] : '',
  )

  const [to, setTo] = useState(initial[1] || '')

  const legacy = Boolean(value) &&
    !FLIGHT_HOURS.includes(value) &&
    !buildFlightRange(initial[0], initial[1] || '')

  function changeMode(next: 'specific' | 'range') {
    if (next === mode) return

    setMode(next)
    setFrom('')
    setTo('')
    onChange('')
  }

  return (
    <fieldset className="space-y-3 min-w-0">
      <legend className="text-sm font-medium">
        ¿A qué hora prefieres volar?
      </legend>

      <div className="flex flex-wrap gap-4 text-sm">
        {([
          ['specific', 'Hora específica'],
          ['range', 'Franja horaria'],
        ] as const).map(([option, label]) => (
          <label
            key={option}
            className="flex items-center gap-2 cursor-pointer"
          >
            <input
              type="radio"
              name={id}
              checked={mode === option}
              onChange={() => changeMode(option)}
            />
            {label}
          </label>
        ))}
      </div>

      {mode === 'specific' ? (
        <label className="block space-y-1">
          <span className="text-sm">Hora preferida</span>

          <select
            className="ot-input w-full min-h-11"
            value={value}
            onChange={e => onChange(e.target.value)}
          >
            <option value="">Seleccionar hora</option>

            {FLIGHT_HOURS.map(hour => (
              <option key={hour} value={hour}>
                {formatFlightHour(hour)}
              </option>
            ))}

            {legacy && (
              <option value={value}>
                {value} (preferencia anterior)
              </option>
            )}
          </select>
        </label>
      ) : (
        <div className="grid grid-cols-2 gap-3">
          <label className="block min-w-0 space-y-1">
            <span className="text-sm">Desde</span>

            <select
              className="ot-input w-full min-h-11"
              value={from}
              onChange={e => {
                const next = e.target.value
                const end = next && to > next ? to : ''

                setFrom(next)
                setTo(end)
                onChange(buildFlightRange(next, end))
              }}
            >
              <option value="">Seleccionar</option>

              {FLIGHT_HOURS.slice(0, -1).map(hour => (
                <option key={hour} value={hour}>
                  {formatFlightHour(hour)}
                </option>
              ))}
            </select>
          </label>

          <label className="block min-w-0 space-y-1">
            <span className="text-sm">Hasta</span>

            <select
              className="ot-input w-full min-h-11"
              disabled={!from}
              value={to}
              onChange={e => {
                setTo(e.target.value)
                onChange(buildFlightRange(from, e.target.value))
              }}
            >
              <option value="">Seleccionar</option>

              {FLIGHT_HOURS.filter(hour => hour > from)
                .map(hour => (
                  <option key={hour} value={hour}>
                    {formatFlightHour(hour)}
                  </option>
                ))}
            </select>
          </label>
        </div>
      )}

      <p className="ot-muted text-xs">
        Hora local de la ciudad de salida. Opcional.
      </p>

      {mode === 'range' && from && !to && (
        <p className="ot-muted text-xs">
          Selecciona la hora final para guardar la franja.
        </p>
      )}
    </fieldset>
  )
}
