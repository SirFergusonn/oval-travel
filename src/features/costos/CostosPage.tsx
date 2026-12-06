import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { supabase } from '../../lib/supabase'
import type { Database } from '../../types/database.types'

type Tipo = Database['public']['Enums']['tipo_servicio']

function money(value: number) {
  return new Intl.NumberFormat('es-CO', {
    style: 'currency',
    currency: 'COP',
    maximumFractionDigits: 0,
  }).format(value)
}

function iso(date: Date) {
  return [
    date.getFullYear(),
    String(date.getMonth() + 1).padStart(2, '0'),
    String(date.getDate()).padStart(2, '0'),
  ].join('-')
}

const PAGE = 50

export function CostosPage() {
  const [desde, setDesde] = useState(() => {
    const now = new Date()
    return iso(new Date(now.getFullYear(), 0, 1))
  })

  const [hasta, setHasta] = useState(() => iso(new Date()))
  const [proyecto, setProyecto] = useState('')
  const [tipo, setTipo] = useState<Tipo | ''>('')
  const [criterio, setCriterio] = useState<'movimiento' | 'viaje'>('movimiento')
  const [tab, setTab] = useState<'proyectos' | 'movimientos' | 'evolucion'>('proyectos')
  const [page, setPage] = useState(0)

  const valid = Boolean(desde && hasta && desde <= hasta)

  const args = {
    p_desde: desde,
    p_hasta: hasta,
    p_proyecto_id: proyecto || undefined,
    p_tipo: tipo || undefined,
  }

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

  const summary = useQuery({
    queryKey: ['gestion', 'costos', args, criterio],
    enabled: valid,
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'resumen_costos_proyectos',
        { ...args, p_criterio: criterio }
      )
      if (error) throw error
      return data ?? []
    },
  })

  const movements = useQuery({
    queryKey: ['gestion', 'movimientos', args, criterio, page],
    enabled: valid && tab === 'movimientos',
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'detalle_costos',
        {
          ...args,
          p_criterio: criterio,
          p_limite: PAGE,
          p_offset: page * PAGE,
        }
      )
      if (error) throw error
      return data ?? []
    },
  })

  const monthly = useQuery({
    queryKey: ['gestion', 'evolucion', args],
    enabled: valid && tab === 'evolucion',
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'evolucion_mensual_costos', args
      )
      if (error) throw error
      return data ?? []
    },
  })

  const rows = summary.data ?? []

  const total = rows.reduce((acc, row) => ({
    neto: acc.neto + Number(row.costo_neto_cop),
    compras: acc.compras + Number(row.compras_cop),
    devoluciones: acc.devoluciones + Number(row.devoluciones_cop),
    penalidades: acc.penalidades + Number(row.penalidades_cop),
    ajustes: acc.ajustes + Number(row.ajustes_cop),
    vuelos: acc.vuelos + Number(row.costo_neto_vuelos_cop),
    hoteles: acc.hoteles + Number(row.costo_neto_hoteles_cop),
  }), {
    neto: 0, compras: 0, devoluciones: 0,
    penalidades: 0, ajustes: 0, vuelos: 0, hoteles: 0,
  })

  const cards = [
    ['Costo neto', total.neto],
    ['Compras', total.compras],
    ['Devoluciones', total.devoluciones],
    ['Penalidades', total.penalidades],
    ['Ajustes', total.ajustes],
    ['Vuelos · neto', total.vuelos],
    ['Hoteles · neto', total.hoteles],
  ] as const

  const field = 'w-full rounded-lg border p-3 bg-transparent text-sm'
  const movementRows = movements.data ?? []
  const count = movementRows[0]?.total_resultados ?? 0

  const maxMonthly = Math.max(
    1,
    ...(monthly.data ?? []).map(r => Math.abs(Number(r.costo_neto_cop)))
  )

  return (
    <div className="space-y-6">
      <header>
        <h1 className="text-2xl font-semibold">Proyectos y costos</h1>
        <p className="ot-muted text-sm mt-1">
          Control financiero de viajes corporativos.
        </p>
      </header>

      <section className="ot-card p-4 grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
        <label className="space-y-1 text-sm">
          <span className="ot-muted">Desde</span>
          <input type="date" className={field} value={desde}
            onChange={e => { setDesde(e.target.value); setPage(0) }} />
        </label>

        <label className="space-y-1 text-sm">
          <span className="ot-muted">Hasta</span>
          <input type="date" className={field} value={hasta}
            onChange={e => { setHasta(e.target.value); setPage(0) }} />
        </label>

        <label className="space-y-1 text-sm">
          <span className="ot-muted">Criterio de fechas</span>
          <select className={field} value={criterio}
            onChange={e => {
              setCriterio(e.target.value as 'movimiento' | 'viaje')
              setPage(0)
            }}>
            <option value="movimiento">Fecha del movimiento</option>
            <option value="viaje">Fecha del viaje</option>
          </select>
        </label>

        <label className="space-y-1 text-sm">
          <span className="ot-muted">Proyecto</span>
          <select className={field} value={proyecto}
            onChange={e => { setProyecto(e.target.value); setPage(0) }}>
            <option value="">Todos los proyectos</option>
            {(projects.data ?? []).map(p => (
              <option key={p.proyecto_id} value={p.proyecto_id}>
                {p.codigo} · {p.nombre}
              </option>
            ))}
          </select>
        </label>

        <label className="space-y-1 text-sm">
          <span className="ot-muted">Servicio</span>
          <select className={field} value={tipo}
            onChange={e => {
              setTipo(e.target.value as Tipo | '')
              setPage(0)
            }}>
            <option value="">Todos los servicios con costo</option>
            <option value="vuelo">Vuelos</option>
            <option value="hotel">Alojamientos</option>
          </select>
        </label>
      </section>

      {!valid && (
        <p className="ot-error">Selecciona un periodo válido.</p>
      )}

      {projects.isError && (
        <p className="ot-error">No fue posible cargar los proyectos.</p>
      )}

      {valid && summary.isPending && (
        <p className="ot-muted">Cargando información financiera...</p>
      )}

      {summary.isError && (
        <p className="ot-error">No fue posible consultar los costos.</p>
      )}

      {valid && summary.isSuccess && (
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
          {cards.map(([label, value]) => (
            <div key={label} className="ot-card p-4">
              <p className="ot-muted text-xs">{label}</p>
              <p className="text-xl font-semibold mt-2"
                style={{
                  color: label === 'Costo neto' ? 'var(--accent)' : undefined,
                }}>
                {money(value)}
              </p>
            </div>
          ))}
        </div>
      )}

      <div className="flex flex-wrap gap-2">
        {([
          ['proyectos', 'Por proyecto'],
          ['movimientos', 'Movimientos'],
          ['evolucion', 'Evolución mensual'],
        ] as const).map(([value, label]) => (
          <button key={value}
            className="rounded-lg border px-4 py-2 text-sm"
            style={{
              borderColor: tab === value ? 'var(--accent)' : 'var(--line)',
              color: tab === value ? 'var(--accent)' : undefined,
            }}
            onClick={() => setTab(value)}>
            {label}
          </button>
        ))}
      </div>

      {valid && tab === 'proyectos' && summary.isSuccess && (
        <section className="ot-card overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="ot-muted text-xs text-left">
                {['Proyecto', 'Vuelos', 'Hoteles', 'Reservas', 'Costo neto'].map(h => (
                  <th key={h} className="p-4 whitespace-nowrap">{h}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <tr key={r.proyecto_id} className="border-t"
                  style={{ borderColor: 'var(--line)' }}>
                  <td className="p-4">
                    <button className="ot-link text-left"
                      onClick={() => {
                        setProyecto(r.proyecto_id)
                        setPage(0)
                        setTab('movimientos')
                      }}>
                      {r.codigo_proyecto}
                    </button>
                    <p className="ot-muted text-xs mt-1">
                      {r.nombre_proyecto}
                    </p>
                  </td>
                  <td className="p-4 whitespace-nowrap">
                    {money(r.costo_neto_vuelos_cop)}
                  </td>
                  <td className="p-4 whitespace-nowrap">
                    {money(r.costo_neto_hoteles_cop)}
                  </td>
                  <td className="p-4">{r.cantidad_reservas}</td>
                  <td className="p-4 font-semibold whitespace-nowrap">
                    {money(r.costo_neto_cop)}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>

          {!rows.length && (
            <p className="ot-muted text-sm p-6 text-center">
              No hay costos registrados para estos filtros.
            </p>
          )}
        </section>
      )}

      {valid && tab === 'movimientos' && (
        <section className="space-y-3">
          {movements.isPending && (
            <p className="ot-muted">Cargando movimientos...</p>
          )}

          {movements.isError && (
            <p className="ot-error">No fue posible consultar los movimientos.</p>
          )}

          {movements.isSuccess && !movementRows.length && (
            <p className="ot-muted">No hay movimientos registrados.</p>
          )}

          {movementRows.map(r => (
            <article key={r.movimiento_id}
              className="ot-card p-4 flex justify-between gap-4">
              <div>
                <Link to={`/gestion/${r.solicitud_id}`}
                  className="ot-link text-sm font-medium">
                  #{r.consecutivo} · {r.codigo_proyecto}
                </Link>
                <p className="text-sm mt-1">{r.concepto}</p>
                <p className="ot-muted text-xs mt-1">
                  {r.fecha_movimiento} · {r.proveedor || 'Sin proveedor'}
                </p>
                <p className="ot-muted text-xs capitalize mt-1">
                  {r.tipo_servicio} · {r.tipo_movimiento}
                  {r.reserva_cancelada && ' · Reserva cancelada'}
                </p>
              </div>
              <p className="font-semibold whitespace-nowrap"
                style={{ color: Number(r.valor_cop) < 0 ? 'var(--good)' : undefined }}>
                {money(r.valor_cop)}
              </p>
            </article>
          ))}

          <div className="flex justify-between items-center text-sm">
            <button disabled={page === 0}
              className="ot-link"
              onClick={() => setPage(p => p - 1)}>Anterior</button>
            <span className="ot-muted">
              Página {page + 1} · {count} movimientos
            </span>
            <button disabled={(page + 1) * PAGE >= count}
              className="ot-link"
              onClick={() => setPage(p => p + 1)}>Siguiente</button>
          </div>
        </section>
      )}

      {valid && tab === 'evolucion' && (
        <section className="ot-card p-5 space-y-5">
          <h2 className="font-semibold">Costo neto mensual</h2>
          <p className="ot-muted text-xs">
            La evolución mensual utiliza siempre la fecha del movimiento.
          </p>

          {monthly.isPending && (
            <p className="ot-muted">Cargando evolución...</p>
          )}

          {monthly.isError && (
            <p className="ot-error">No fue posible consultar la evolución.</p>
          )}

          {(monthly.data ?? []).map(r => (
            <div key={r.mes} className="space-y-2">
              <div className="flex justify-between text-sm">
                <span className="ot-muted">{r.mes.slice(0, 7)}</span>
                <span>{money(r.costo_neto_cop)}</span>
              </div>
              <div className="h-3 rounded-full"
                style={{ background: 'var(--line-soft)' }}>
                <div className="h-full rounded-full"
                  style={{
                    width: `${Math.abs(Number(r.costo_neto_cop)) / maxMonthly * 100}%`,
                    background: Number(r.costo_neto_cop) < 0
                      ? 'var(--good)' : 'var(--accent)',
                  }} />
              </div>
            </div>
          ))}
        </section>
      )}
    </div>
  )
}
