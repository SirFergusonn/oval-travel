import { useId, useState } from 'react'
import { MapPin, ChevronDown } from 'lucide-react'
import {
  searchCities,
  type CityOption,
} from '../../config/city-search'

interface Props {
  label: string
  value: string
  disabled?: boolean
  onChange: (value: string) => void
  onSelect: (city: CityOption) => void
}

export function CityAutocomplete({
  label,
  value,
  disabled,
  onChange,
  onSelect,
}: Props) {
  const id = useId()
  const [open, setOpen] = useState(false)
  const [active, setActive] = useState(-1)
  const options = open ? searchCities(value) : []

  function select(city: CityOption) {
    onSelect(city)
    setOpen(false)
    setActive(-1)
  }

  return (
    <div
      className="relative min-w-0 space-y-1.5"
      onBlur={e => {
        if (!e.currentTarget.contains(e.relatedTarget)) {
          setOpen(false)
        }
      }}
    >
      <label htmlFor={id} className="text-sm font-medium">
        {label}
      </label>

      <div className="relative">
        <input
          id={id}
          className="ot-input w-full ot-city-input"
          placeholder="Buscar ciudad..."
          autoComplete="off"
          role="combobox"
          aria-autocomplete="list"
          aria-expanded={open && options.length > 0}
          aria-controls={id + '-options'}
          aria-activedescendant={
            open && active >= 0 && options[active]
              ? id + '-' + active
              : undefined
          }
          disabled={disabled}
          value={value}
          onFocus={() => setOpen(true)}
          onChange={e => {
            onChange(e.target.value)
            setActive(-1)
            setOpen(true)
          }}
          onKeyDown={e => {
            if (e.key === 'Escape') {
              setOpen(false)
            } else if (e.key === 'ArrowDown') {
              e.preventDefault()
              setOpen(true)
              setActive(i => Math.min(i + 1, Math.max(0, options.length - 1)))
            } else if (e.key === 'ArrowUp') {
              e.preventDefault()
              setActive(i => Math.max(0, i - 1))
            } else if (e.key === 'Enter' && open && options[active]) {
              e.preventDefault()
              select(options[active])
            }
          }}
        />

        <ChevronDown
          size={16}
          className="absolute right-3 top-1/2 -translate-y-1/2 pointer-events-none ot-muted"
        />
      </div>

      {open && options.length > 0 && !disabled && (
        <div
          id={id + '-options'}
          role="listbox"
          aria-label={label}
          className="ot-city-options"
        >
          {options.map((city, i) => (
            <button
              key={city.city + city.country}
              id={id + '-' + i}
              type="button"
              role="option"
              aria-selected={active === i}
              className={'ot-city-option' + (active === i ? ' active' : '')}
              onMouseDown={e => e.preventDefault()}
              onClick={() => select(city)}
            >
              <MapPin size={17} className="ot-muted shrink-0" />

              <span className="flex-1 min-w-0 text-left">
                <span className="block font-semibold text-sm">
                  {city.city}
                </span>
                <span className="block ot-muted text-xs">
                  {city.country}
                </span>
              </span>

              {city.code && (
                <span className="ot-muted text-xs font-semibold">
                  {city.code}
                </span>
              )}
            </button>
          ))}
        </div>
      )}
    </div>
  )
}
