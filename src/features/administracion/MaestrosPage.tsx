import { useState } from 'react'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'
import { supabase } from '../../lib/supabase'
import type { Database } from '../../types/database.types'

type Functions = Database['public']['Functions']
type Colaborador = Functions['listar_colaboradores_admin']['Returns'][number]
type Documento = Functions['listar_documentos_viaje']['Returns'][number]
type Rol = Database['public']['Enums']['rol_usuario']

const field = 'w-full rounded-lg border p-3 bg-transparent text-sm'
const primary = 'rounded-lg px-4 py-2 text-sm font-medium text-white'
const PAGE = 30

function errorText(error: unknown) {
  if (error && typeof error === 'object' && 'message' in error) {
    return String(error.message)
  }
  return 'No fue posible completar la operación.'
}

const roleLabels: Record<Rol, string> = {
  consultor: 'Consultor',
  gestor: 'Gestor de viajes',
  administrador: 'Administrador',
}

export function MaestrosPage({ usuarios = false }: {
  usuarios?: boolean
}) {
  const client = useQueryClient()
  const [search, setSearch] = useState('')
  const [page, setPage] = useState(0)
  const [selected, setSelected] = useState<Colaborador | null>(null)
  const [busy, setBusy] = useState(false)
  const [role, setRole] = useState<Rol>('consultor')
  const [reason, setReason] = useState('')

  const [editing, setEditing] = useState(false)
  const [documentId, setDocumentId] = useState('')
  const [tipo, setTipo] = useState('pasaporte')
  const [numero, setNumero] = useState('')
  const [pais, setPais] = useState('')
  const [visa, setVisa] = useState('')
  const [vencimiento, setVencimiento] = useState('')

  const collaborators = useQuery({
    queryKey: ['gestion', 'colaboradores', search, page],
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'listar_colaboradores_admin',
        {
          p_busqueda: search,
          p_limite: PAGE,
          p_offset: page * PAGE,
        }
      )
      if (error) throw error
      return data ?? []
    },
  })

  const documents = useQuery({
    queryKey: ['gestion', 'documentos', selected?.empleado_id],
    enabled: Boolean(selected) && !usuarios,
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'listar_documentos_viaje',
        {
          p_empleado_id: selected!.empleado_id,
          p_incluir_inactivos: true,
        }
      )
      if (error) throw error
      return data ?? []
    },
  })

  const alerts = useQuery({
    queryKey: ['gestion', 'alertas-documentales'],
    enabled: !usuarios,
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'listar_alertas_documentales',
        { p_limite: 30, p_offset: 0 }
      )
      if (error) throw error
      return data ?? []
    },
  })

  const rows = collaborators.data ?? []
  const total = rows[0]?.total_resultados ?? 0

  async function run(action: () => Promise<void>, success: string) {
    if (busy) return
    setBusy(true)
    try {
      await action()
      toast.success(success)
      await client.invalidateQueries({ queryKey: ['gestion'] })
    } catch (error) {
      toast.error(errorText(error))
    } finally {
      setBusy(false)
    }
  }

  function openDocument(doc?: Documento) {
    setDocumentId(doc?.documento_id || '')
    setTipo(doc?.tipo || 'pasaporte')
    setNumero(doc?.numero || '')
    setPais(doc?.pais || '')
    setVisa(doc?.tipo_visa || '')
    setVencimiento(doc?.fecha_vencimiento || '')
    setReason('')
    setEditing(true)
  }

  async function saveDocument() {
    if (!selected || !numero.trim() || !reason.trim()) return

    await run(async () => {
      const args = {
        p_empleado_id: selected.empleado_id,
        p_documento_id: documentId || null,
        p_tipo: tipo,
        p_numero: numero.trim(),
        p_pais: pais.trim() || null,
        p_tipo_visa: visa.trim() || null,
        p_fecha_vencimiento: vencimiento || null,
        p_motivo: reason.trim(),
      }

      const { error } = await supabase.rpc(
        'guardar_documento_viaje',
        args as Functions['guardar_documento_viaje']['Args']
      )
      if (error) throw error
      setEditing(false)
    }, 'Documento guardado.')
  }

  async function deactivateDocument(id: string) {
    const motivo = window.prompt('Motivo de desactivación')
    if (!motivo?.trim()) return

    await run(async () => {
      const { error } = await supabase.rpc(
        'desactivar_documento_viaje',
        { p_documento_id: id, p_motivo: motivo.trim() }
      )
      if (error) throw error
    }, 'Documento desactivado.')
  }

  async function changeRole() {
    if (!selected?.usuario_id || !reason.trim()) return
    if (!window.confirm('¿Confirmas el cambio de permisos?')) return

    await run(async () => {
      const { error } = await supabase.rpc('cambiar_rol_usuario', {
        p_usuario_id: selected.usuario_id,
        p_nuevo_rol: role,
        p_motivo: reason.trim(),
      })
      if (error) throw error
      setSelected(null)
    }, 'Rol actualizado.')
  }

  async function changeAccount(active: boolean) {
    if (!selected?.usuario_id) return
    const motivo = window.prompt('Motivo del cambio de estado')
    if (!motivo?.trim()) return
    if (!window.confirm('¿Confirmas el cambio de acceso?')) return

    await run(async () => {
      const { error } = await supabase.rpc(
        'actualizar_estado_cuenta',
        {
          p_usuario_id: selected.usuario_id,
          p_activo: active,
          p_motivo: motivo.trim(),
        }
      )
      if (error) throw error
      setSelected(null)
    }, 'Estado de cuenta actualizado.')
  }

  return (
    <div className="space-y-6">
      <header>
        <h1 className="text-2xl font-semibold">
          {usuarios ? 'Usuarios y roles' : 'Colaboradores'}
        </h1>
        <p className="ot-muted text-sm mt-1">
          {usuarios
            ? 'Administra los permisos y accesos a Oval Travel.'
            : 'Consulta el maestro y la documentación de viajeros.'}
        </p>
      </header>

      {!usuarios && (
        <details className="ot-card p-5">
          <summary className="cursor-pointer font-semibold">
            Alertas documentales
          </summary>
          <div className="space-y-3 mt-4">
            {alerts.isError && (
              <p className="ot-error">{errorText(alerts.error)}</p>
            )}
            {alerts.isSuccess && !alerts.data.length && (
              <p className="ot-muted text-sm">No hay alertas.</p>
            )}
            {(alerts.data ?? []).map(a => (
              <div key={a.documento_id}
                className="flex justify-between gap-3 text-sm">
                <div>
                  <p>{a.nombre}</p>
                  <p className="ot-muted text-xs">
                    {a.tipo} · {a.fecha_vencimiento}
                  </p>
                </div>
                <span style={{ color: 'var(--warn)' }}>
                  {a.estado}
                </span>
              </div>
            ))}
          </div>
        </details>
      )}

      <section className="ot-card p-4">
        <input
          className={field}
          placeholder="Buscar por nombre o correo..."
          value={search}
          onChange={e => {
            setSearch(e.target.value)
            setPage(0)
          }}
        />
      </section>

      {collaborators.isPending && (
        <p className="ot-muted">Cargando colaboradores...</p>
      )}

      {collaborators.isError && (
        <p className="ot-error">{errorText(collaborators.error)}</p>
      )}

      <section className="ot-card overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            <tr className="text-left ot-muted text-xs">
              <th className="p-4">Colaborador</th>
              <th className="p-4">Estado</th>
              <th className="p-4">Rol</th>
              <th className="p-4">Cuenta</th>
              <th className="p-4">Acción</th>
            </tr>
          </thead>
          <tbody>
            {rows.map(r => (
              <tr key={r.empleado_id} className="border-t"
                style={{ borderColor: 'var(--line)' }}>
                <td className="p-4">
                  <p className="font-medium">{r.nombre}</p>
                  <p className="ot-muted text-xs">{r.correo}</p>
                </td>
                <td className="p-4">
                  {r.activo ? 'Activo' : 'Inactivo'}
                </td>
                <td className="p-4">
                  {r.rol ? roleLabels[r.rol] : 'Sin rol'}
                </td>
                <td className="p-4">{r.estado_cuenta}</td>
                <td className="p-4">
                  <button className="ot-link"
                    onClick={() => {
                      setSelected(r)
                      setRole(r.rol || 'consultor')
                      setReason('')
                      setEditing(false)
                    }}>
                    {usuarios ? 'Gestionar' : 'Documentos'}
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>

        {collaborators.isSuccess && !rows.length && (
          <p className="ot-muted text-center p-6">
            No hay resultados.
          </p>
        )}
      </section>

      <div className="flex justify-between items-center text-sm">
        <button className="ot-link" disabled={!page}
          onClick={() => setPage(p => p - 1)}>
          Anterior
        </button>
        <span className="ot-muted">
          Página {page + 1} · {total} registros
        </span>
        <button className="ot-link"
          disabled={(page + 1) * PAGE >= total}
          onClick={() => setPage(p => p + 1)}>
          Siguiente
        </button>
      </div>

      {selected && (
        <div className="fixed inset-0 z-50 overflow-y-auto p-4"
          style={{ background: 'rgba(0,0,0,.65)' }}>
          <section className="ot-card max-w-2xl mx-auto my-8 p-6 space-y-5"
            role="dialog" aria-modal="true"
            aria-label={usuarios ? 'Gestionar usuario' : 'Documentos'}
            style={{ background: 'var(--surface)' }}>

            <div className="flex justify-between gap-3">
              <div>
                <h2 className="text-lg font-semibold">{selected.nombre}</h2>
                <p className="ot-muted text-sm">{selected.correo}</p>
              </div>
              <button disabled={busy}
                onClick={() => setSelected(null)}>
                Cerrar
              </button>
            </div>

            {usuarios ? (
              selected.usuario_id ? (
                <div className="space-y-4">
                  <label className="block space-y-1 text-sm">
                    <span>Rol</span>
                    <select className={field} value={role}
                      onChange={e => setRole(e.target.value as Rol)}>
                      {Object.entries(roleLabels).map(([value, label]) => (
                        <option key={value} value={value}>{label}</option>
                      ))}
                    </select>
                  </label>
                  <label className="block space-y-1 text-sm">
                    <span>Motivo del cambio</span>
                    <input className={field} value={reason}
                      onChange={e => setReason(e.target.value)} />
                  </label>
                  <button className={primary}
                    style={{ background: 'var(--accent)' }}
                    disabled={busy || !reason.trim() || role === selected.rol}
                    onClick={() => void changeRole()}>
                    Guardar rol
                  </button>
                  <div className="border-t pt-4 flex gap-4 text-sm"
                    style={{ borderColor: 'var(--line)' }}>
                    <button className="ot-link" disabled={busy}
                      onClick={() => void changeAccount(true)}>
                      Habilitar cuenta
                    </button>
                    <button disabled={busy}
                      style={{ color: 'var(--bad)' }}
                      onClick={() => void changeAccount(false)}>
                      Deshabilitar cuenta
                    </button>
                  </div>
                </div>
              ) : (
                <p className="ot-muted text-sm">
                  El colaborador aún no tiene una cuenta vinculada.
                </p>
              )
            ) : (
              <div className="space-y-4">
                <div className="flex justify-between items-center">
                  <h3 className="font-semibold">Documentos de viaje</h3>
                  <button className="ot-link text-sm"
                    onClick={() => openDocument()}>
                    Añadir documento
                  </button>
                </div>

                {documents.isPending && (
                  <p className="ot-muted">Cargando documentos...</p>
                )}
                {documents.isError && (
                  <p className="ot-error">{errorText(documents.error)}</p>
                )}

                {(documents.data ?? []).map(doc => (
                  <div key={doc.documento_id}
                    className="rounded-lg border p-4 space-y-2"
                    style={{ borderColor: 'var(--line)' }}>
                    <p className="font-medium capitalize">{doc.tipo}</p>
                    <p className="ot-muted text-sm">
                      {doc.pais} · Vence: {doc.fecha_vencimiento || 'Sin fecha'}
                    </p>
                    <p className="text-xs">
                      {doc.activo ? doc.estado : 'Inactivo'}
                    </p>
                    {doc.activo && (
                      <div className="flex gap-4 text-sm">
                        <button className="ot-link"
                          onClick={() => openDocument(doc)}>Editar</button>
                        <button disabled={busy}
                          style={{ color: 'var(--bad)' }}
                          onClick={() => void deactivateDocument(doc.documento_id)}>
                          Desactivar
                        </button>
                      </div>
                    )}
                  </div>
                ))}

                {editing && (
                  <div className="border rounded-lg p-4 space-y-3"
                    style={{ borderColor: 'var(--line)' }}>
                    <h3 className="font-semibold">Datos del documento</h3>

                    <select className={field} value={tipo}
                      onChange={e => setTipo(e.target.value)}>
                      <option value="pasaporte">Pasaporte</option>
                      <option value="visa">Visa</option>
                    </select>

                    <input className={field} placeholder="Número"
                      value={numero} onChange={e => setNumero(e.target.value)} />

                    <input className={field} placeholder="País"
                      value={pais} onChange={e => setPais(e.target.value)} />

                    {tipo === 'visa' && (
                      <input className={field} placeholder="Tipo de visa"
                        value={visa} onChange={e => setVisa(e.target.value)} />
                    )}

                    <label className="block text-sm space-y-1">
                      <span>Fecha de vencimiento</span>
                      <input type="date" className={field}
                        value={vencimiento}
                        onChange={e => setVencimiento(e.target.value)} />
                    </label>

                    <input className={field} placeholder="Motivo"
                      value={reason} onChange={e => setReason(e.target.value)} />

                    <div className="flex justify-end gap-3">
                      <button onClick={() => setEditing(false)}
                        disabled={busy}>Cancelar</button>
                      <button className={primary}
                        style={{ background: 'var(--accent)' }}
                        disabled={busy || !numero.trim() || !reason.trim()}
                        onClick={() => void saveDocument()}>
                        Guardar documento
                      </button>
                    </div>
                  </div>
                )}
              </div>
            )}
          </section>
        </div>
      )}
    </div>
  )
}
