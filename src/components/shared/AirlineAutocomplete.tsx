import { useId, useState } from 'react'
import { ChevronDown, Plane } from 'lucide-react'
import airlines from '../../config/airlines.json'

interface Props {
  label: string
  value: string
  onChange: (value: string) => void
}

const normalize = (value: string) =>
  value.normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim()

const catalog = airlines.map(airline => ({
  ...airline,
  search: normalize(
    `${airline.name} ${airline.code} ${airline.country}`
  ),
}))

export function AirlineAutocomplete({
  label,
  value,
  onChange,
}: Props) {
  const id = useId()
  const [open, setOpen] = useState(false)
  const [active, setActive] = useState(-1)
  const [query, setQuery] = useState('')

  const term = normalize(query)

  const matches = catalog
    .filter(a => a.search.includes(term))
    .slice(0, 40)

  const options = [
    { name: 'Sin preferencia', code: '', value: '' },
    ...matches.map(a => ({
      name: a.name,
      code: a.code,
      value: a.name,
    })),
    ...(query.trim() && !catalog.some(
      a => normalize(a.name) === term
    ) ? [{
      name: `Usar "${query.trim()}"`,
      code: '',
      value: query.trim(),
    }] : []),
  ]

  function select(next: string) {
    onChange(next)
    setOpen(false)
    setQuery('')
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
          placeholder="Seleccionar aerolínea"
          autoComplete="off"
          role="combobox"
          aria-autocomplete="list"
          aria-expanded={open}
          aria-controls={open ? id + '-options' : undefined}
          aria-activedescendant={
            open && active >= 0
              ? `${id}-${active}` : undefined
          }
          value={open ? query : value}
          onFocus={() => {
            setQuery('')
            setActive(-1)
            setOpen(true)
          }}
          onChange={e => {
            setQuery(e.target.value)
            setActive(-1)
            setOpen(true)
          }}
          onKeyDown={e => {
            if (e.key === 'Escape') {
              setOpen(false)
            } else if (e.key === 'ArrowDown') {
              e.preventDefault()
              setOpen(true)
              setActive(i =>
                Math.min(i + 1, options.length - 1)
              )
            } else if (e.key === 'ArrowUp') {
              e.preventDefault()
              setActive(i => Math.max(0, i - 1))
            } else if (e.key === 'Enter' && open) {
              e.preventDefault()
              if (options[active]) {
                select(options[active].value)
              }
            }
          }}
        />
        <ChevronDown
          size={16}
          className="absolute right-3 top-1/2 -translate-y-1/2 pointer-events-none ot-muted"
        />
      </div>

      {open && (
        <div
          id={id + '-options'}
          role="listbox"
          aria-label={label}
          className="ot-city-options max-h-64 overflow-y-auto"
        >
          {options.map((option, i) => (
            <button
              key={`${option.code}-${option.name}-${i}`}
              id={`${id}-${i}`}
              type="button"
              role="option"
              aria-selected={active === i}
              className={
                'ot-city-option' +
                (active === i ? ' active' : '')
              }
              onMouseDown={e => e.preventDefault()}
              onClick={() => select(option.value)}
            >
              <Plane size={17} className="ot-muted shrink-0" />
              <span className="flex-1 min-w-0 text-left text-sm">
                {option.name}
              </span>
              {option.code && (
                <span className="ot-muted text-xs font-semibold">
                  {option.code}
                </span>
              )}
            </button>
          ))}
        </div>
      )}
    </div>
  )
}
