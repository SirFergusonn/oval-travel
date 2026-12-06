import { Link } from 'react-router-dom'
import { useState } from 'react'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import { Search, RefreshCw, ChevronLeft, ChevronRight } from 'lucide-react'
import { toast } from 'sonner'
import { supabase } from '../../lib/supabase'
import { StatusBadge } from '../../components/ui/StatusBadge'
import type { Database } from '../../types/database.types'

type Functions = Database['public']['Functions']
type Solicitud = Functions['bandeja_administrativa']['Returns'][number]
type Estado = Database['public']['Enums']['estado_solicitud']

const PAGE_SIZE = 20

const estados: { value: Estado | ''; label: string }[] = [
  { value: '', label: 'Todas las solicitudes' },
  { value: 'pendiente', label: 'Pendientes' },
  { value: 'en_gestion', label: 'En gestión' },
  { value: 'confirmada', label: 'Confirmadas' },
  { value: 'cancelada', label: 'Canceladas' },
]

function dateLabel(value: string | null) {
  if (!value) return 'Sin definir'
  return new Intl.DateTimeFormat('es-CO', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    timeZone: 'America/Bogota',
  }).format(new Date(value.slice(0, 10) + 'T12:00:00-05:00'))
}

function errorMessage(error: unknown) {
  if (
    typeof error === 'object' &&
    error !== null &&
    'message' in error
  ) return String(error.message)

  return 'No fue posible completar la operación.'
}

export function GestionPage() {
  const queryClient = useQueryClient()

  const [search, setSearch] = useState('')
  const [estado, setEstado] = useState<Estado | ''>('')
  const [sinAsignar, setSinAsignar] = useState(false)
  const [gestor, setGestor] = useState('')
  const [page, setPage] = useState(0)
  const [busy, setBusy] = useState(false)
  const [selected, setSelected] = useState<Solicitud | null>(null)
  const [responsable, setResponsable] = useState('')

  const gestores = useQuery({
    queryKey: ['gestion', 'gestores'],
    queryFn: async () => {
      const { data, error } = await supabase.rpc('listar_gestores')
      if (error) throw error
      return data ?? []
    },
  })

  const solicitudes = useQuery({
    queryKey: [
      'gestion', 'bandeja',
      search, estado, sinAsignar, gestor, page,
    ],
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'bandeja_administrativa',
        {
          p_busqueda: search.trim(),
          p_estado: estado || undefined,
          p_gestor_id: gestor || undefined,
          p_sin_asignar: sinAsignar,
          p_limite: PAGE_SIZE,
          p_offset: page * PAGE_SIZE,
        },
      )
      if (error) throw error
      return data ?? []
    },
  })

  const rows = solicitudes.data ?? []
  const total = rows[0]?.total_resultados ?? 0

  async function refresh() {
    await queryClient.invalidateQueries({
      queryKey: ['gestion'],
    })
  }

  async function tomar(solicitud: Solicitud) {
    setBusy(true)

    try {
      const { error } = await supabase.rpc('tomar_solicitud', {
        p_solicitud_id: solicitud.solicitud_id,
        p_version: solicitud.version,
      })

      if (error) throw error

      toast.success('Solicitud tomada correctamente.')
      await refresh()
    } catch (error) {
      toast.error(errorMessage(error))
      await refresh()
    } finally {
      setBusy(false)
    }
  }

  async function asignar() {
    if (!selected || !responsable) return

    setBusy(true)

    try {
      const { error } = await supabase.rpc('asignar_solicitud', {
        p_solicitud_id: selected.solicitud_id,
        p_version: selected.version,
        p_gestor_id: responsable,
      })

      if (error) throw error

      toast.success('Responsable actualizado.')
      setSelected(null)
      setResponsable('')
      await refresh()
    } catch (error) {
      toast.error(errorMessage(error))
      setSelected(null)
      await refresh()
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="space-y-6">
      <header className="flex items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-semibold">
            Bandeja de gestión
          </h1>
          <p className="ot-muted text-sm mt-1">
            Gestiona las solicitudes de viajes corporativos.
          </p>
        </div>

        <button
          type="button"
          className="rounded-lg border p-3"
          style={{ borderColor: 'var(--line)' }}
          onClick={() => void refresh()}
          aria-label="Actualizar solicitudes"
        >
          <RefreshCw size={18} />
        </button>
      </header>

      <section className="ot-card p-4 space-y-4">
        <div className="flex items-center gap-3">
          <Search size={18} />

          <input
            className="w-full bg-transparent outline-none"
            placeholder="Buscar solicitud, proyecto o viajero..."
            value={search}
            onChange={event => {
              setSearch(event.target.value)
              setPage(0)
            }}
          />
        </div>

        <div className="grid sm:grid-cols-2 gap-3">
          <select
            className="rounded-lg border p-3 bg-transparent"
            style={{ borderColor: 'var(--line)' }}
            value={estado}
            onChange={event => {
              setEstado(event.target.value as Estado | '')
              setPage(0)
            }}
          >
            {estados.map(item => (
              <option key={item.value} value={item.value}>
                {item.label}
              </option>
            ))}
          </select>

          <select
            className="rounded-lg border p-3 bg-transparent"
            style={{ borderColor: 'var(--line)' }}
            value={gestor}
            onChange={event => {
              setGestor(event.target.value)
              setPage(0)
            }}
          >
            <option value="">Todos los responsables</option>
            {(gestores.data ?? []).map(item => (
              <option
                key={item.usuario_id}
                value={item.usuario_id}
              >
                {item.nombre}
              </option>
            ))}
          </select>
        </div>

        <label className="flex items-center gap-2 text-sm">
          <input
            type="checkbox"
            checked={sinAsignar}
            onChange={event => {
              setSinAsignar(event.target.checked)
              setPage(0)
            }}
          />
          Mostrar únicamente solicitudes sin responsable
        </label>
      </section>

      {solicitudes.isPending && (
        <p className="ot-muted">Cargando solicitudes...</p>
      )}

      {solicitudes.isError && (
        <div className="ot-error">
          {errorMessage(solicitudes.error)}
        </div>
      )}

      {solicitudes.isSuccess && rows.length === 0 && (
        <section className="ot-card p-8 text-center">
          <p className="font-medium">No hay solicitudes</p>
          <p className="ot-muted text-sm mt-2">
            No encontramos resultados para los filtros seleccionados.
          </p>
        </section>
      )}

      <div className="space-y-3">
        {rows.map(item => (
          <article
            key={item.solicitud_id}
            className="ot-card p-5 space-y-4"
          >
            <div className="flex flex-wrap justify-between gap-3">
              <div>
                <p className="ot-muted text-xs">
                  Solicitud #{item.consecutivo}
                </p>
                <h2 className="font-semibold mt-1">
                  {item.nombre_proyecto}
                </h2>
                <p className="ot-muted text-sm">
                  {item.codigo_proyecto} · {item.solicitante}
                </p>
              </div>

              <StatusBadge estado={item.estado} />
            </div>

            <div>
              <p className="text-lg font-semibold">
                {item.ciudad_origen || 'Origen por definir'}
                {' → '}
                {item.ciudad_destino || 'Destino por definir'}
              </p>
              <p className="ot-muted text-sm">
                {dateLabel(item.primera_salida)}
                {' — '}
                {dateLabel(item.ultima_fecha)}
              </p>
            </div>

            <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 text-sm">
              <div>
                <p className="ot-muted text-xs">Viajeros</p>
                <p>{item.cantidad_viajeros}</p>
              </div>
              <div>
                <p className="ot-muted text-xs">Servicios</p>
                <p>{item.cantidad_servicios}</p>
              </div>
              <div>
                <p className="ot-muted text-xs">Prioridad</p>
                <p className="capitalize">
                  {item.prioridad || 'Normal'}
                </p>
              </div>
              <div>
                <p className="ot-muted text-xs">Responsable</p>
                <p>{item.nombre_gestor || 'Sin asignar'}</p>
              </div>
            </div>

            <Link
              to={`/gestion/${item.solicitud_id}`}
              className="ot-link inline-block text-sm font-medium"
            >
              Ver y gestionar solicitud →
            </Link>

            {(item.estado === 'pendiente' ||
              item.estado === 'en_gestion') && (
              <div
                className="flex flex-wrap gap-3 border-t pt-4"
                style={{ borderColor: 'var(--line)' }}
              >
                {item.estado === 'pendiente' && (
                  <button
                    type="button"
                    disabled={busy}
                    className="rounded-lg px-4 py-2 text-sm font-medium"
                    style={{
                      background: 'var(--accent)',
                      color: '#fff',
                    }}
                    onClick={() => void tomar(item)}
                  >
                    Tomar solicitud
                  </button>
                )}

                <button
                  type="button"
                  disabled={busy}
                  className="rounded-lg border px-4 py-2 text-sm"
                  style={{ borderColor: 'var(--line)' }}
                  onClick={() => {
                    setSelected(item)
                    setResponsable(item.gestor_id || '')
                  }}
                >
                  {item.gestor_id
                    ? 'Cambiar responsable'
                    : 'Asignar responsable'}
                </button>
              </div>
            )}
          </article>
        ))}
      </div>

      {total > 0 && (
        <div className="flex items-center justify-between">
          <p className="ot-muted text-sm">
            {page * PAGE_SIZE + 1}–{Math.min(
              (page + 1) * PAGE_SIZE, total
            )} de {total}
          </p>

          <div className="flex gap-2">
            <button
              type="button"
              disabled={page === 0}
              onClick={() => setPage(p => p - 1)}
              aria-label="Página anterior"
            >
              <ChevronLeft size={22} />
            </button>
            <button
              type="button"
              disabled={(page + 1) * PAGE_SIZE >= total}
              onClick={() => setPage(p => p + 1)}
              aria-label="Página siguiente"
            >
              <ChevronRight size={22} />
            </button>
          </div>
        </div>
      )}

      {selected && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4"
          style={{ background: 'rgba(0,0,0,.6)' }}
        >
          <section
            className="ot-card w-full max-w-md p-6 space-y-4"
            style={{ background: 'var(--surface)' }}
            role="dialog"
            aria-modal="true"
            aria-label="Asignar responsable"
          >
            <h2 className="text-lg font-semibold">
              Asignar responsable
            </h2>

            <p className="ot-muted text-sm">
              Solicitud #{selected.consecutivo}
            </p>

            <select
              className="w-full rounded-lg border p-3 bg-transparent"
              style={{ borderColor: 'var(--line)' }}
              value={responsable}
              onChange={event =>
                setResponsable(event.target.value)
              }
            >
              <option value="">Selecciona un gestor</option>
              {(gestores.data ?? []).map(item => (
                <option
                  key={item.usuario_id}
                  value={item.usuario_id}
                >
                  {item.nombre}
                </option>
              ))}
            </select>

            <div className="flex justify-end gap-3">
              <button
                type="button"
                disabled={busy}
                onClick={() => setSelected(null)}
                className="px-4 py-2 text-sm"
              >
                Cancelar
              </button>
              <button
                type="button"
                disabled={busy || !responsable}
                onClick={() => void asignar()}
                className="rounded-lg px-4 py-2 text-sm"
                style={{
                  background: 'var(--accent)',
                  color: '#fff',
                }}
              >
                {busy ? 'Guardando...' : 'Confirmar'}
              </button>
            </div>
          </section>
        </div>
      )}
    </div>
  )
}
