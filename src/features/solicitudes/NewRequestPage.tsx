import { useRef, useState } from 'react'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import { useNavigate } from 'react-router-dom'
import {
  ArrowLeft, ArrowRight, Plus, Save, Send, X,
} from 'lucide-react'
import { toast } from 'sonner'
import { Button } from '../../components/ui/Button'
import { Field } from '../../components/ui/Field'
import { PageHeader } from '../../components/ui/PageHeader'
import { QueryError } from '../../components/ui/QueryError'
import {
  ETAPAS_SOLICITUD,
  TIPOS_ITINERARIO,
} from '../../config/travel'
import { travelService } from '../../services/travel.service'
import { ServiceEditor } from './ServiceEditor'
import { nuevoServicio } from './solicitud.types'
import type { RestoredRequest } from './restore-request'
import type {
  SolicitudForm,
  TipoServicio,
} from './solicitud.types'
import type { CorporateUser } from '../auth/auth.types'
import type { Json } from '../../types/database.types'

export function NewRequestPage({
  user,
  initialRequest,
}: {
  user: CorporateUser
  initialRequest?: RestoredRequest
}) {
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const creationKey = useRef(crypto.randomUUID())
  const lock = useRef(false)
  const draft = useRef<{ id: string; version: number } | null>(
    initialRequest
      ? {
          id: initialRequest.id,
          version: initialRequest.version,
        }
      : null,
  )

  const editingPending = initialRequest?.estado === 'pendiente'

  const [step, setStep] = useState(0)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [savedAt, setSavedAt] = useState('')
  const [projectSearch, setProjectSearch] = useState('')
  const [employeeSearch, setEmployeeSearch] = useState('')

  const [form, setForm] = useState<SolicitudForm>(initialRequest?.form ?? {
    proyecto_id: '',
    tipo_itinerario: 'solo_ida',
    comentarios: '',
    viajeros: [{
      empleado_id: user.empleado_id,
      nombre: user.nombre,
      observaciones: '',
    }],
    servicios: [],
  })

  const projects = useQuery({
    queryKey: ['eligible-projects', user.usuario_id, projectSearch],
    queryFn: () => travelService.proyectos(projectSearch),
  })

  const employees = useQuery({
    queryKey: ['eligible-employees', user.usuario_id, employeeSearch],
    queryFn: () => travelService.colaboradores(employeeSearch),
  })

  function addService(tipo: TipoServicio) {
    setForm(f => ({
      ...f,
      servicios: [
        ...f.servicios,
        nuevoServicio(tipo, f.viajeros),
      ],
    }))
  }

  function removeTraveler(id: string) {
    setForm(f => ({
      ...f,
      viajeros: f.viajeros.filter(v => v.empleado_id !== id),
      servicios: f.servicios.map(s => ({
        ...s,
        viajeros: s.viajeros.filter(v => v.empleado_id !== id),
      })),
    }))
  }

  async function persist(send = false) {
    if (lock.current) return false

    if (!form.proyecto_id || !form.viajeros.length) {
      setError('Selecciona un proyecto y al menos un viajero.')
      return false
    }

    if (send || editingPending) {
      const flights = form.servicios.filter(s => s.tipo === 'vuelo')

      if (!flights.length) {
        setError('Debes registrar al menos un vuelo.')
        return false
      }

      if (form.servicios.some(s => !s.viajeros.length)) {
        setError('Cada servicio debe tener viajeros asignados.')
        return false
      }

      if (form.viajeros.some(v =>
        !flights.some(s =>
          s.viajeros.some(a => a.empleado_id === v.empleado_id),
        ),
      )) {
        setError('Todos los viajeros deben tener un vuelo asignado.')
        return false
      }
    }

    lock.current = true
    setBusy(true)
    setError('')

    try {
      if (editingPending) {
        if (!draft.current) {
          throw new Error('Solicitud no disponible.')
        }

        const result = await travelService.editarPendiente({
          p_solicitud_id: draft.current.id,
          p_version: draft.current.version,
          p_proyecto_id: form.proyecto_id,
          p_tipo_itinerario: form.tipo_itinerario,
          p_comentarios: form.comentarios,
          p_viajeros: form.viajeros.map(v => ({
            empleado_id: v.empleado_id,
            observaciones: v.observaciones,
          })),
          p_servicios: JSON.parse(
            JSON.stringify(form.servicios),
          ) as Json,
        })

        if (!result) {
          throw new Error('No se actualizaron los cambios.')
        }

        draft.current.version = result.version

        await Promise.all([
          queryClient.invalidateQueries({
            queryKey: ['my-trips', user.usuario_id],
          }),
          queryClient.invalidateQueries({
            queryKey: [
              'trip-detail',
              user.usuario_id,
              draft.current.id,
            ],
          }),
          queryClient.invalidateQueries({
            queryKey: ['request-edit', user.usuario_id],
          }),
          queryClient.invalidateQueries({
            queryKey: ['dashboard-personal', user.usuario_id],
          }),
        ])

        return true
      }

      if (!draft.current) {
        const created = await travelService.crearBorrador(
          creationKey.current,
          form.proyecto_id,
          form.tipo_itinerario,
        )

        if (!created) throw new Error('No se creó el borrador.')

        draft.current = {
          id: created.id,
          version: created.version,
        }
      }

      const header = await travelService.guardarDatos({
        p_solicitud_id: draft.current.id,
        p_version: draft.current.version,
        p_proyecto_id: form.proyecto_id,
        p_tipo_itinerario: form.tipo_itinerario,
        p_comentarios: form.comentarios,
      })

      if (!header) throw new Error('No se guardaron los datos.')

      draft.current.version = header.version

      const viajeros = form.viajeros.map(v => ({
        empleado_id: v.empleado_id,
        observaciones: v.observaciones,
      }))

      const servicios = JSON.parse(
        JSON.stringify(form.servicios),
      ) as Json

      const itinerary = await travelService.guardarItinerario({
        solicitudId: draft.current.id,
        version: draft.current.version,
        viajeros,
        servicios,
      })

      if (!itinerary) throw new Error('No se guardó el itinerario.')

      draft.current.version = itinerary.version

      if (send) {
        await travelService.enviar(
          draft.current.id,
          draft.current.version,
        )
      }

      setSavedAt(new Date().toLocaleTimeString('es-CO', {
        hour: '2-digit',
        minute: '2-digit',
      }))

      await Promise.all([
        queryClient.invalidateQueries({
          queryKey: ['my-trips', user.usuario_id],
        }),
        queryClient.invalidateQueries({
          queryKey: ['dashboard-personal', user.usuario_id],
        }),
      ])

      return true
    } catch (e) {
      const message =
        typeof e === 'object' && e !== null && 'message' in e
          ? String(e.message)
          : 'No fue posible guardar la solicitud.'

      setError(message)
      return false
    } finally {
      lock.current = false
      setBusy(false)
    }
  }

  const serviceType: TipoServicio | null =
    step === 1 ? 'vuelo'
      : step === 2 ? 'hotel'
        : step === 3 ? 'traslado'
          : null

  return (
    <div className="max-w-5xl mx-auto space-y-5">
      <PageHeader
        section="Espacio personal / Solicitudes"
        title={
          editingPending
            ? 'Editar solicitud'
            : initialRequest
              ? 'Continuar borrador'
              : 'Nueva solicitud de viaje'
        }
        description="Organiza tu itinerario corporativo."
      />

      <nav
        aria-label="Etapas de la solicitud"
        className="grid grid-cols-5 gap-2"
      >
        {ETAPAS_SOLICITUD.map((label, i) => (
          <button
            key={label}
            type="button"
            disabled={busy || i > step}
            onClick={() => setStep(i)}
            aria-current={step === i ? 'step' : undefined}
            className="flex flex-col items-center gap-2 text-center"
          >
            <span
              className="w-8 h-8 rounded-full flex items-center justify-center font-semibold"
              style={{
                background: step === i
                  ? 'var(--accent)'
                  : 'var(--raise)',
                color: step === i
                  ? 'var(--accent-fg)'
                  : 'var(--muted)',
              }}
            >
              {i + 1}
            </span>
            <span className="text-[10px] sm:text-xs">{label}</span>
          </button>
        ))}
      </nav>

      <fieldset disabled={busy} className="min-w-0 space-y-4">
        {step === 0 && (
          <section className="ot-card space-y-5">
            <h2>Datos generales</h2>

            <Field
              label="Buscar proyecto"
              value={projectSearch}
              onChange={e => setProjectSearch(e.target.value)}
              placeholder="Código o nombre"
            />

            {projects.isError && (
              <QueryError retry={() => void projects.refetch()} />
            )}

            <label className="block space-y-1">
              <span>Proyecto</span>
              <select
                className="ot-input"
                value={form.proyecto_id}
                onChange={e => setForm(f => ({
                  ...f,
                  proyecto_id: e.target.value,
                }))}
              >
                <option value="">Seleccionar proyecto</option>
                {(projects.data ?? []).map(p => (
                  <option key={p.proyecto_id} value={p.proyecto_id}>
                    {p.codigo} — {p.nombre}
                  </option>
                ))}
              </select>
            </label>

            <div>
              <div className="mb-2 font-medium">Tipo de itinerario</div>
              <div className="grid sm:grid-cols-3 gap-3">
                {TIPOS_ITINERARIO.map(t => (
                  <button
                    key={t.value}
                    type="button"
                    aria-pressed={form.tipo_itinerario === t.value}
                    className="rounded-lg border p-4 text-left"
                    style={{
                      borderColor: form.tipo_itinerario === t.value
                        ? 'var(--accent)'
                        : 'var(--line)',
                      background: form.tipo_itinerario === t.value
                        ? 'var(--accent-soft)'
                        : 'var(--sunk)',
                    }}
                    onClick={() => setForm(f => ({
                      ...f,
                      tipo_itinerario: t.value,
                    }))}
                  >
                    <div className="font-semibold">{t.label}</div>
                    <div className="ot-muted text-xs mt-1">
                      {t.description}
                    </div>
                  </button>
                ))}
              </div>
            </div>

            <div className="space-y-3">
              <h3>Viajeros</h3>

              {form.viajeros.map(v => (
                <div
                  key={v.empleado_id}
                  className="flex items-center justify-between rounded-lg border p-3"
                  style={{ borderColor: 'var(--line)' }}
                >
                  <span>{v.nombre}</span>
                  <Button
                    onClick={() => removeTraveler(v.empleado_id)}
                    aria-label={`Retirar ${v.nombre}`}
                  >
                    <X size={16} />
                  </Button>
                </div>
              ))}

              <Field
                label="Buscar colaborador"
                value={employeeSearch}
                onChange={e => setEmployeeSearch(e.target.value)}
              />

              {employees.isError && (
                <QueryError retry={() => void employees.refetch()} />
              )}

              <div className="max-h-48 overflow-auto space-y-1">
                {(employees.data ?? [])
                  .filter(e =>
                    !form.viajeros.some(
                      v => v.empleado_id === e.id,
                    ),
                  )
                  .map(e => (
                    <button
                      key={e.id}
                      type="button"
                      className="ot-btn w-full justify-between"
                      onClick={() => setForm(f => ({
                        ...f,
                        viajeros: [
                          ...f.viajeros,
                          {
                            empleado_id: e.id,
                            nombre: e.nombre,
                            observaciones: '',
                          },
                        ],
                      }))}
                    >
                      {e.nombre}
                      <Plus size={16} />
                    </button>
                  ))}
              </div>
            </div>

            <label className="block space-y-1">
              <span>Comentarios generales</span>
              <textarea
                className="ot-input min-h-24"
                maxLength={5000}
                value={form.comentarios}
                onChange={e => setForm(f => ({
                  ...f,
                  comentarios: e.target.value,
                }))}
              />
            </label>
          </section>
        )}

        {serviceType && (
          <>
            {form.servicios
              .filter(s => s.tipo === serviceType)
              .map((s, i) => (
                <ServiceEditor
                  key={s.id}
                  servicio={s}
                  viajeros={form.viajeros}
                  index={i}
                  onChange={value => setForm(f => ({
                    ...f,
                    servicios: f.servicios.map(item =>
                      item.id === s.id ? value : item,
                    ),
                  }))}
                  onRemove={() => setForm(f => ({
                    ...f,
                    servicios: f.servicios.filter(
                      item => item.id !== s.id,
                    ),
                  }))}
                />
              ))}

            <Button onClick={() => addService(serviceType)}>
              <Plus size={17} />
              Agregar {serviceType === 'hotel' ? 'hotel' : serviceType}
            </Button>

            {serviceType !== 'vuelo' && (
              <p className="ot-muted">
                Esta etapa es opcional.
              </p>
            )}
          </>
        )}

        {step === 4 && (
          <section className="ot-card space-y-5">
            <h2>Revisión de la solicitud</h2>

            <div>
              <div className="ot-muted text-xs">Viajeros</div>
              {form.viajeros.map(v => (
                <div key={v.empleado_id}>{v.nombre}</div>
              ))}
            </div>

            {form.servicios.map(s => (
              <div
                key={s.id}
                className="border-t pt-3"
                style={{ borderColor: 'var(--line)' }}
              >
                <div className="font-semibold capitalize">{s.tipo}</div>
                <div>
                  {s.tipo === 'vuelo'
                    ? `${s.ciudad_origen} → ${s.ciudad_destino}`
                    : s.tipo === 'hotel'
                      ? s.nombre_hotel || s.ciudad_destino
                      : `${s.direccion_recogida} → ${s.direccion_destino}`}
                </div>
                <div className="ot-muted text-sm">
                  {s.fecha_inicio || 'Fecha por definir'}
                  {' · '}
                  {s.viajeros.length} viajeros
                </div>
              </div>
            ))}

            <p className="ot-muted">
              La solicitud será enviada al equipo administrativo.
              El sistema validará el itinerario antes de aceptar el envío.
            </p>
          </section>
        )}
      </fieldset>

      {error && (
        <div className="ot-error" role="alert">{error}</div>
      )}

      <footer
        className="ot-card flex flex-wrap items-center justify-between gap-3"
      >
        <div className="flex flex-wrap items-center gap-2">
          <Button
            disabled={step === 0 || busy}
            onClick={() => setStep(s => s - 1)}
          >
            <ArrowLeft size={16} />
            Anterior
          </Button>

          {!editingPending && (
            <Button
              disabled={busy}
              onClick={async () => {
                if (await persist()) {
                  toast.success('Borrador guardado.')
                }
              }}
            >
              <Save size={16} />
              Guardar
            </Button>
          )}
        </div>

        <span className="ot-muted text-xs">
          {busy
            ? 'Guardando…'
            : savedAt
              ? `Guardado a las ${savedAt}`
              : 'Cambios sin guardar'}
        </span>

        {step < 4 ? (
          <Button
            variant="primary"
            disabled={busy}
            onClick={async () => {
              if (editingPending || await persist()) {
                setStep(s => s + 1)
              }
            }}
          >
            Continuar
            <ArrowRight size={16} />
          </Button>
        ) : (
          <Button
            variant="primary"
            disabled={busy}
            onClick={async () => {
              if (await persist(true)) {
                toast.success(
                  editingPending
                    ? 'Solicitud actualizada correctamente.'
                    : 'Solicitud enviada correctamente.',
                )
                navigate(
                  draft.current
                    ? `/viajes/${draft.current.id}`
                    : '/viajes',
                )
              }
            }}
          >
            <Send size={16} />
            {editingPending
              ? 'Confirmar cambios'
              : 'Enviar solicitud'}
          </Button>
        )}
      </footer>
    </div>
  )
}
