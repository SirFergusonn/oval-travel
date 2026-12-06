import { Backpack, Luggage } from 'lucide-react'

export interface BaggagePreferences {
  equipaje_mochila?: boolean
  equipaje_10kg?: boolean
  equipaje_15kg?: boolean
  equipaje_23kg?: boolean
}

interface Props {
  value: BaggagePreferences
  onChange: (value: BaggagePreferences) => void
}

export function BaggageSelector({ value, onChange }: Props) {
  const cabin = value.equipaje_10kg === true
  const checked = value.equipaje_23kg === true
  const personal = value.equipaje_mochila === true

  return (
    <div className="space-y-3">
      <div className="grid sm:grid-cols-2 gap-2">
        {([
          [false, 'Solo morral', 'Artículo personal'],
          [true, 'Morral + cabina', 'Maleta de 10 kg'],
        ] as const).map(([withCabin, label, description]) => {
          const active = personal && cabin === withCabin
          const Icon = withCabin ? Luggage : Backpack

          return (
            <button
              key={label}
              type="button"
              aria-pressed={active}
              onClick={() => onChange({
                ...value,
                equipaje_mochila: true,
                equipaje_10kg: withCabin,
                equipaje_15kg: false,
              })}
              className="rounded-lg border p-3 text-left space-y-2"
              style={{
                borderColor: active
                  ? 'var(--accent)' : 'var(--line)',
                background: active
                  ? 'var(--accent-soft)' : 'var(--surface)',
              }}
            >
              <Icon size={20} />
              <div className="font-medium text-sm">{label}</div>
              <div className="ot-muted text-xs">{description}</div>
            </button>
          )
        })}
      </div>

      <label
        className="rounded-lg border p-3 flex items-center gap-3 cursor-pointer"
        style={{
          borderColor: checked
            ? 'var(--accent)' : 'var(--line)',
          background: checked
            ? 'var(--accent-soft)' : 'var(--surface)',
        }}
      >
        <input
          type="checkbox"
          checked={checked}
          onChange={e => onChange({
            ...value,
            equipaje_mochila: true,
            equipaje_23kg: e.target.checked,
            equipaje_15kg: false,
          })}
        />
        <Luggage size={20} />
        <div>
          <div className="font-medium text-sm">
            Incluir equipaje de bodega
          </div>
          <div className="ot-muted text-xs">Maleta de 23 kg</div>
        </div>
      </label>

      {value.equipaje_15kg && (
        <p className="ot-muted text-xs">
          Preferencia anterior: equipaje de 15 kg.
          Selecciona una opción para actualizarla.
        </p>
      )}
    </div>
  )
}
