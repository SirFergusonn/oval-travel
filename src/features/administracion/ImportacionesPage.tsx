import { createId } from '../../lib/utils'
import { errorMessage as message } from '../viajes/trip-detail'
import { useState } from 'react'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'
import { supabase } from '../../lib/supabase'
import type { Json } from '../../types/database.types'

type Tipo = 'colaboradores' | 'proyectos'

function parseCSV(text: string): Record<string, string>[] {
  const source = text.replace(/^\uFEFF/, '')
  const first = source.split(/\r?\n/)[0]
  const delimiter = first.includes(';') ? ';' : ','
  const rows: string[][] = []
  let row: string[] = []
  let cell = ''
  let quoted = false

  for (let i = 0; i < source.length; i++) {
    const c = source[i]

    if (c === '"') {
      if (quoted && source[i + 1] === '"') {
        cell += '"'
        i++
      } else {
        quoted = !quoted
      }
    } else if (c === delimiter && !quoted) {
      row.push(cell.trim())
      cell = ''
    } else if ((c === '\n' || c === '\r') && !quoted) {
      if (c === '\r' && source[i + 1] === '\n') i++
      row.push(cell.trim())
      if (row.some(Boolean)) rows.push(row)
      row = []
      cell = ''
    } else {
      cell += c
    }
  }

  if (quoted) throw new Error('El CSV contiene comillas sin cerrar.')

  row.push(cell.trim())
  if (row.some(Boolean)) rows.push(row)

  const headers = rows.shift()?.map(h => h.trim().toLowerCase()) ?? []

  if (!headers.length || !rows.length) {
    throw new Error('El archivo no contiene registros.')
  }

  if (new Set(headers).size !== headers.length || headers.some(h => !h)) {
    throw new Error('El archivo contiene encabezados vacíos o duplicados.')
  }

  return rows.map((values, index) => {
    if (values.length !== headers.length) {
      throw new Error(`Revisa la cantidad de columnas en la fila ${index + 2}.`)
    }
    return Object.fromEntries(headers.map((h, i) => [h, values[i]]))
  })
}

export function ImportacionesPage() {
  const client = useQueryClient()
  const [tipo, setTipo] = useState<Tipo>('colaboradores')
  const [records, setRecords] = useState<Record<string, string>[]>([])
  const [filename, setFilename] = useState('')
  const [preview, setPreview] = useState<Json | null>(null)
  const [key, setKey] = useState('')
  const [busy, setBusy] = useState(false)
  const [deactivate, setDeactivate] = useState(false)
  const [page, setPage] = useState(0)

  const history = useQuery({
    queryKey: ['gestion', 'importaciones', tipo, page],
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'listar_importaciones',
        { p_tipo: tipo, p_limite: 20, p_offset: page * 20 }
      )
      if (error) throw error
      return data ?? []
    },
  })

  function reset() {
    setRecords([])
    setFilename('')
    setPreview(null)
    setDeactivate(false)
    setKey('')
  }

  async function load(file: File) {
    reset()
    try {
      const parsed = parseCSV(await file.text())
      setRecords(parsed)
      setFilename(file.name)
      setKey(createId())
    } catch (error) {
      toast.error(message(error))
    }
  }

  async function validate() {
    setBusy(true)
    setPreview(null)
    try {
      const rpc = tipo === 'colaboradores'
        ? 'previsualizar_importacion_colaboradores'
        : 'previsualizar_importacion_proyectos'

      const { data, error } = await supabase.rpc(
        rpc, { p_registros: records }
      )
      if (error) throw error
      setPreview(data)
      if (
        data && typeof data === 'object' &&
        !Array.isArray(data) && data.valida === true
      ) {
        toast.success('Archivo validado correctamente.')
      } else {
        toast.error('El archivo contiene datos que debes corregir.')
      }
    } catch (error) {
      toast.error(message(error))
    } finally {
      setBusy(false)
    }
  }

  const result =
    preview && typeof preview === 'object' && !Array.isArray(preview)
      ? preview : null

  const fingerprint =
    result?.valida === true &&
    typeof result.huella_validacion === 'string'
      ? result.huella_validacion : ''

  async function apply() {
    if (!fingerprint || !records.length || busy) return

    const warning = deactivate
      ? 'Se actualizará el maestro y podrán desactivarse registros ausentes. ¿Continuar?'
      : '¿Confirmas la actualización del maestro?'

    if (!window.confirm(warning)) return

    setBusy(true)
    try {
      const rpc = tipo === 'colaboradores'
        ? 'aplicar_importacion_colaboradores'
        : 'aplicar_importacion_proyectos'

      const { data, error } = await supabase.rpc(rpc, {
        p_registros: records,
        p_nombre_archivo: filename,
        p_clave_importacion: key,
        p_huella_validacion: fingerprint,
        p_desactivar_ausentes: deactivate,
      })

      if (error) throw error
      if (
        !data || typeof data !== 'object' ||
        Array.isArray(data) || data.estado !== 'aplicada'
      ) {
        throw new Error('No se pudo confirmar la actualización.')
      }

      toast.success('Maestro actualizado correctamente.')
      reset()
      await client.invalidateQueries({ queryKey: ['gestion'] })
    } catch (error) {
      toast.error(message(error))
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="space-y-6">
      <header>
        <h1 className="text-2xl font-semibold">Importaciones</h1>
        <p className="ot-muted text-sm mt-1">
          Actualiza los maestros corporativos de forma controlada.
        </p>
      </header>

      <section className="ot-card p-5 space-y-5">
        <div className="flex gap-3">
          {(['colaboradores', 'proyectos'] as Tipo[]).map(t => (
            <button key={t}
              disabled={busy}
              className="rounded-lg border px-4 py-2 capitalize text-sm"
              style={{
                borderColor: tipo === t ? 'var(--accent)' : 'var(--line)',
                color: tipo === t ? 'var(--accent)' : undefined,
              }}
              onClick={() => {
                setTipo(t)
                setPage(0)
                reset()
              }}>
              {t}
            </button>
          ))}
        </div>

        <div className="rounded-lg border border-dashed p-6 space-y-3"
          style={{ borderColor: 'var(--line)' }}>
          <h2 className="font-semibold">Seleccionar archivo CSV</h2>
          <p className="ot-muted text-sm">
            Utiliza encabezados compatibles con el maestro de {tipo}.
            Selecciona el archivo actualizado.
          </p>
          <input key={tipo}
            type="file" accept=".csv,text/csv"
            disabled={busy}
            onChange={e => {
              const file = e.target.files?.[0]
              if (file) void load(file)
            }} />
          {filename && (
            <p className="text-sm">{filename} · {records.length} registros</p>
          )}
        </div>

        {records.length > 0 && (
          <div className="space-y-4">
            <div className="overflow-x-auto">
              <table className="w-full text-xs">
                <thead>
                  <tr>
                    {Object.keys(records[0]).map(h => (
                      <th key={h} className="p-2 text-left">{h}</th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {records.slice(0, 5).map((r, i) => (
                    <tr key={i}>
                      {Object.values(r).map((v, j) => (
                        <td key={j} className="p-2 whitespace-nowrap">{v}</td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <button className="rounded-lg px-4 py-2 text-sm text-white"
              style={{ background: 'var(--accent)' }}
              disabled={busy}
              onClick={() => void validate()}>
              {busy ? 'Procesando...' : 'Validar archivo'}
            </button>
          </div>
        )}

        {result && (
          <div className="space-y-4 border-t pt-4"
            style={{ borderColor: 'var(--line)' }}>
            <h3 className="font-semibold">Resultado de validación</h3>

            <p className="text-sm font-medium">
              {result.valida === true
                ? 'El archivo está listo para actualizarse.'
                : 'Corrige los errores antes de continuar.'}
            </p>

            <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
              {[
                ['total_registros', 'Total de registros'],
                ['nuevos', 'Nuevos'],
                ['actualizados', 'Actualizados'],
                ['reactivados', 'Reactivados'],
                ['sin_cambios', 'Sin cambios'],
                ['por_desactivar', 'Ausentes del archivo'],
              ].map(([key, label]) => (
                typeof result[key] === 'number' && (
                  <div key={key} className="rounded-lg border p-3"
                    style={{ borderColor: 'var(--line)' }}>
                    <p className="ot-muted text-xs">{label}</p>
                    <p className="text-xl font-semibold mt-1">
                      {String(result[key])}
                    </p>
                  </div>
                )
              ))}
            </div>

            {Array.isArray(result.errores) &&
              result.errores.length > 0 && (
                <div className="rounded-lg border p-4 space-y-2"
                  style={{ borderColor: 'var(--line)' }}>
                  <h4 className="font-medium">
                    Registros que debes corregir
                  </h4>
                  {result.errores.map((item, i) => {
                    if (!item || typeof item !== 'object' ||
                      Array.isArray(item)) return null

                    return (
                      <p key={i} className="text-sm ot-error">
                        Registro {String(item.fila ?? i + 1)}
                        {' · '}
                        {String(item.correo ?? item.codigo ?? '')}
                        {' · '}
                        {String(item.error ?? 'Revisa los datos')}
                      </p>
                    )
                  })}
                </div>
              )}

            {[
              { title: 'Ver cambios por registro', rows: result.detalle },
              { title: 'Ver registros ausentes', rows: result.ausentes },
            ].map(({ title, rows }) => (
              Array.isArray(rows) && rows.length > 0 && (
                <details key={title}>
                  <summary className="cursor-pointer text-sm font-medium">
                    {title} ({rows.length})
                  </summary>

                  <div className="mt-3 max-h-80 overflow-auto">
                    {rows.map((item, i) => {
                      if (!item || typeof item !== 'object' ||
                        Array.isArray(item)) return null

                      const actions: Record<string, string> = {
                        nuevo: 'Nuevo',
                        actualizado: 'Actualizado',
                        reactivado: 'Reactivado',
                        sin_cambios: 'Sin cambios',
                      }

                      return (
                        <div key={i}
                          className="flex justify-between gap-3 py-2 border-b text-sm"
                          style={{ borderColor: 'var(--line)' }}>
                          <div>
                            <p className="font-medium">
                              {String(item.nombre ?? item.correo ??
                                item.codigo ?? 'Registro')}
                            </p>
                            <p className="ot-muted text-xs">
                              {String(item.correo ?? item.codigo ?? '')}
                            </p>
                          </div>
                          <span className="ot-muted">
                            {item.protegido === true
                              ? 'Cuenta protegida'
                              : actions[String(item.accion)] ?? 'Ausente'}
                          </span>
                        </div>
                      )
                    })}
                  </div>
                </details>
              )
            ))}

            <label className="flex items-center gap-2 text-sm">
              <input type="checkbox"
                checked={deactivate}
                disabled={busy || !fingerprint}
                onChange={e => setDeactivate(e.target.checked)} />
              Desactivar registros que no aparezcan en el archivo
            </label>

            <button className="rounded-lg px-4 py-2 text-sm text-white"
              style={{ background: 'var(--accent)' }}
              disabled={busy || !fingerprint}
              onClick={() => void apply()}>
              Confirmar actualización
            </button>

            {!fingerprint && (
              <p className="ot-muted text-xs">
                El archivo todavía no está listo para actualizarse.
                Revisa el resultado de la validación.
              </p>
            )}
          </div>
        )}
      </section>

      <section className="space-y-3">
        <h2 className="font-semibold">Historial de importaciones</h2>

        {history.isError && (
          <p className="ot-error">{message(history.error)}</p>
        )}

        {(history.data ?? []).map(r => (
          <article key={r.importacion_id}
            className="ot-card p-4 space-y-3">
            <div className="flex justify-between gap-3">
              <div>
                <p className="font-medium">{r.nombre_archivo}</p>
                <p className="ot-muted text-xs">
                  {r.responsable} · {new Date(r.created_at).toLocaleString('es-CO')}
                </p>
              </div>
              <span className="text-sm capitalize">{r.estado}</span>
            </div>
            <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 text-xs">
              <span>Total: {r.total_registros}</span>
              <span>Nuevos: {r.registros_nuevos}</span>
              <span>Actualizados: {r.registros_actualizados}</span>
              <span>Reactivados: {r.registros_reactivados}</span>
              <span>Sin cambios: {r.registros_sin_cambios}</span>
              <span>Desactivados: {r.registros_desactivados}</span>
              <span>Con error: {r.registros_con_error}</span>
            </div>
          </article>
        ))}

        <div className="flex justify-between text-sm">
          <button className="ot-link" disabled={!page}
            onClick={() => setPage(p => p - 1)}>Anterior</button>
          <button className="ot-link"
            disabled={(history.data?.length ?? 0) < 20}
            onClick={() => setPage(p => p + 1)}>Siguiente</button>
        </div>
      </section>
    </div>
  )
}
