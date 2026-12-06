import { useId, useState } from 'react'

interface Props {
  value: string
  onChange: (value: string) => void
}

export function SuggestedFlight({
  value,
  onChange,
}: Props) {
  const id = useId()
  const [enabled, setEnabled] = useState(Boolean(value))

  return (
    <fieldset className="space-y-3 min-w-0">
      <legend className="text-sm font-medium">
        ¿Ya cuentas con algún número de vuelo
        para agilizar la gestión de tu viaje?
      </legend>

      <div className="flex gap-5 text-sm">
        <label className="flex items-center gap-2 cursor-pointer">
          <input
            type="radio"
            name={id}
            checked={enabled}
            onChange={() => setEnabled(true)}
          />
          Sí
        </label>

        <label className="flex items-center gap-2 cursor-pointer">
          <input
            type="radio"
            name={id}
            checked={!enabled}
            onChange={() => {
              setEnabled(false)
              onChange('')
            }}
          />
          No
        </label>
      </div>

      {enabled && (
        <label className="block space-y-1">
          <span className="text-sm">
            Número de vuelo sugerido
          </span>
          <input
            className="ot-input w-full min-h-11"
            placeholder="Ej. AV 9456"
            maxLength={20}
            autoComplete="off"
            value={value}
            onChange={e =>
              onChange(e.target.value.toUpperCase())
            }
          />
          <span className="block ot-muted text-xs">
            Referencia opcional para el equipo de gestión.
          </span>
        </label>
      )}
    </fieldset>
  )
}
