import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import {
  ChevronLeft, ChevronRight, Plane, Hotel, Car,
} from 'lucide-react'
import { supabase } from '../../lib/supabase'
import { StatusBadge } from '../../components/ui/StatusBadge'
import type { Database } from '../../types/database.types'

type Tipo = Database['public']['Enums']['tipo_servicio']
type Estado = Database['public']['Enums']['estado_solicitud']

const icons = {
  vuelo: Plane,
  hotel: Hotel,
  traslado: Car,
}

const labels = {
  vuelo: 'Vuelo',
  hotel: 'Alojamiento',
  traslado: 'Traslado',
}

const colors = {
  vuelo: '#528ce5',
  hotel: '#35a57b',
  traslado: '#c99446',
}

function iso(date: Date) {
  return [
    date.getFullYear(),
    String(date.getMonth() + 1).padStart(2, '0'),
    String(date.getDate()).padStart(2, '0'),
  ].join('-')
}

function monthLabel(date: Date) {
  return date.toLocaleDateString('es-CO', {
    month: 'long',
    year: 'numeric',
  })
}

function names(value: unknown) {
  if (!Array.isArray(value)) return ''
  return value.map(v => v.nombre).filter(Boolean).join(', ')
}

export function CalendarioPage() {
  const [month, setMonth] = useState(() => {
    const now = new Date()
    return new Date(now.getFullYear(), now.getMonth(), 1)
  })

  const [tipo, setTipo] = useState<Tipo | ''>('')
  const [estado, setEstado] = useState<Estado | ''>('')
  const [proyecto, setProyecto] = useState('')
  const [empleado, setEmpleado] = useState('')
  const [selected, setSelected] = useState('')
  const [view, setView] = useState<'mes' | 'agenda'>('mes')

  const year = month.getFullYear()
  const m = month.getMonth()

  const desde = iso(new Date(year, m, 1))
  const hasta = iso(new Date(year, m + 1, 0))
  const count = new Date(year, m + 1, 0).getDate()
  const offset = (new Date(year, m, 1).getDay() + 6) % 7

  const projects = useQuery({
    queryKey: ['gestion', 'proyectos-catalogo'],
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'listar_proyectos_elegibles',
        { p_busqueda: '', p_limite: 100 }
      )
      if (error) throw error
      return data ?? []
    },
  })

  const employees = useQuery({
    queryKey: ['gestion', 'viajeros-catalogo'],
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'listar_colaboradores_elegibles',
        { p_busqueda: '' }
      )
      if (error) throw error
      return data ?? []
    },
  })

  const calendar = useQuery({
    queryKey: [
      'gestion', 'calendario', desde, hasta,
      tipo, estado, proyecto, empleado,
    ],
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'calendario_administrativo',
        {
          p_desde: desde,
          p_hasta: hasta,
          p_tipo: tipo || undefined,
          p_estado: estado || undefined,
          p_proyecto_id: proyecto || undefined,
          p_empleado_id: empleado || undefined,
        }
      )
      if (error) throw error
      return data ?? []
    },
  })

  const rows = calendar.data ?? []

  const visible = selected
    ? rows.filter(r =>
        r.fecha_inicio <= selected &&
        r.fecha_fin >= selected
      )
    : rows

  function move(delta: number) {
    setMonth(new Date(year, m + delta, 1))
    setSelected('')
  }

  const field = 'rounded-lg border p-3 bg-transparent text-sm w-full'

  return (
    <div className="space-y-6">
      <header>
        <h1 className="text-2xl font-semibold">Calendario</h1>
        <p className="ot-muted text-sm mt-1">
          Consulta la programación de viajes corporativos.
        </p>
      </header>

      <section className="ot-card p-4 grid sm:grid-cols-2 lg:grid-cols-4 gap-3">
        <select className={field} value={proyecto}
          aria-label="Proyecto"
          onChange={e => setProyecto(e.target.value)}>
          <option value="">Todos los proyectos</option>
          {(projects.data ?? []).map(p => (
            <option key={p.proyecto_id} value={p.proyecto_id}>
              {p.codigo} · {p.nombre}
            </option>
          ))}
        </select>

        <select className={field} value={empleado}
          aria-label="Viajero"
          onChange={e => setEmpleado(e.target.value)}>
          <option value="">Todos los viajeros</option>
          {(employees.data ?? []).map(e => (
            <option key={e.id} value={e.id}>{e.nombre}</option>
          ))}
        </select>

        <select className={field} value={tipo}
          aria-label="Tipo de servicio"
          onChange={e => setTipo(e.target.value as Tipo | '')}>
          <option value="">Todos los servicios</option>
          <option value="vuelo">Vuelos</option>
          <option value="hotel">Alojamientos</option>
          <option value="traslado">Traslados</option>
        </select>

        <select className={field} value={estado}
          aria-label="Estado"
          onChange={e => setEstado(e.target.value as Estado | '')}>
          <option value="">Todos los estados</option>
          <option value="pendiente">Pendientes</option>
          <option value="en_gestion">En gestión</option>
          <option value="confirmada">Confirmadas</option>
        </select>
      </section>

      {(projects.isError || employees.isError) && (
        <p className="ot-error text-sm">
          No fue posible cargar todos los filtros.
        </p>
      )}

      <div className="grid grid-cols-3 gap-3">
        {(['vuelo', 'hotel', 'traslado'] as Tipo[]).map(t => {
          const Icon = icons[t]
          return (
            <div key={t} className="ot-card p-4">
              <Icon size={20} style={{ color: colors[t] }} />
              <p className="text-2xl font-semibold mt-2">
                {rows.filter(r => r.tipo === t).length}
              </p>
              <p className="ot-muted text-xs">{labels[t]}</p>
            </div>
          )
        })}
      </div>

      <section className="ot-card p-4 space-y-4">
        <div className="flex flex-wrap justify-between items-center gap-3">
          <div className="flex items-center gap-3">
            <button onClick={() => move(-1)}
              aria-label="Mes anterior">
              <ChevronLeft size={20} />
            </button>

            <h2 className="font-semibold capitalize">
              {monthLabel(month)}
            </h2>

            <button onClick={() => move(1)}
              aria-label="Mes siguiente">
              <ChevronRight size={20} />
            </button>
          </div>

          <div className="flex gap-3 text-sm">
            <button className="ot-link" onClick={() => {
              const now = new Date()
              setMonth(new Date(now.getFullYear(), now.getMonth(), 1))
              setSelected('')
            }}>Hoy</button>

            <button className="ot-link"
              onClick={() => setView(view === 'mes' ? 'agenda' : 'mes')}>
              {view === 'mes' ? 'Ver agenda' : 'Ver mes'}
            </button>
          </div>
        </div>

        {calendar.isPending && (
          <p className="ot-muted text-sm">Cargando calendario...</p>
        )}

        {calendar.isError && (
          <p className="ot-error">No fue posible cargar el calendario.</p>
        )}

        {view === 'mes' && (
          <div className="grid grid-cols-7 gap-1">
            {['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'].map(day => (
              <div key={day}
                className="text-center ot-muted text-xs py-2">
                {day}
              </div>
            ))}

            {Array.from({ length: offset }, (_, i) => (
              <div key={`empty-${i}`} />
            ))}

            {Array.from({ length: count }, (_, i) => {
              const day = iso(new Date(year, m, i + 1))
              const events = rows.filter(r =>
                r.fecha_inicio <= day && r.fecha_fin >= day
              )

              return (
                <button key={day}
                  className="rounded-lg border p-2 min-h-20 text-left overflow-hidden"
                  style={{
                    borderColor: selected === day
                      ? 'var(--accent)' : 'var(--line)',
                    background: selected === day
                      ? 'var(--line-soft)' : 'transparent',
                  }}
                  onClick={() => setSelected(selected === day ? '' : day)}
                >
                  <span className="text-xs font-medium">{i + 1}</span>

                  <div className="space-y-1 mt-2">
                    {events.slice(0, 3).map(e => (
                      <div key={e.servicio_id}
                        className="text-xs truncate rounded px-1"
                        style={{
                          color: colors[e.tipo],
                          background: `${colors[e.tipo]}18`,
                        }}>
                        {e.titulo}
                      </div>
                    ))}

                    {events.length > 3 && (
                      <p className="ot-muted text-xs">
                        +{events.length - 3}
                      </p>
                    )}
                  </div>
                </button>
              )
            })}
          </div>
        )}
      </section>

      <section className="space-y-3">
        <div className="flex justify-between items-center">
          <h2 className="font-semibold">
            {selected ? `Agenda · ${selected}` : 'Agenda del mes'}
          </h2>

          {selected && (
            <button className="ot-link text-sm"
              onClick={() => setSelected('')}>
              Ver todo el mes
            </button>
          )}
        </div>

        {calendar.isSuccess && !visible.length && (
          <div className="ot-card p-6 text-center ot-muted text-sm">
            No hay servicios programados para este periodo.
          </div>
        )}

        {visible.map(r => {
          const Icon = icons[r.tipo]

          return (
            <Link key={r.servicio_id}
              to={`/gestion/${r.solicitud_id}`}
              className="ot-card p-4 flex gap-4 items-start">
              <Icon size={22} style={{ color: colors[r.tipo] }} />

              <div className="flex-1 min-w-0">
                <p className="font-semibold">{r.titulo}</p>
                <p className="ot-muted text-xs mt-1">
                  #{r.consecutivo} · {r.codigo_proyecto}
                  {' · '}{r.nombre_proyecto}
                </p>
                <p className="text-sm mt-2">
                  {r.fecha_inicio}
                  {r.hora_inicio && ` · ${r.hora_inicio.slice(0, 5)}`}
                  {r.fecha_fin !== r.fecha_inicio && ` — ${r.fecha_fin}`}
                </p>
                <p className="ot-muted text-xs mt-1">
                  {names(r.viajeros)}
                </p>
                <p className="text-xs mt-2"
                  style={{ color: r.gestionado ? 'var(--good)' : 'var(--warn)' }}>
                  {r.gestionado ? 'Servicio gestionado' : 'Por gestionar'}
                </p>
              </div>

              <StatusBadge estado={r.estado} />
            </Link>
          )
        })}
      </section>
    </div>
  )
}
