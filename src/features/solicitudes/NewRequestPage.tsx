import { useCallback, useEffect, useRef, useState } from 'react'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import { useBlocker, useNavigate } from 'react-router-dom'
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
import { RequestReview } from './RequestReview'
import { nuevoServicio } from './solicitud.types'
import type { RestoredRequest } from './restore-request'
import type {
  SolicitudForm,
  TipoServicio,
} from './solicitud.types'
import type { CorporateUser } from '../auth/auth.types'
import type { Json } from '../../types/database.types'

function prepareFlights(
  form: SolicitudForm,
  tipo: SolicitudForm['tipo_itinerario'],
): SolicitudForm {
  const flights = form.servicios.filter(
    s => s.tipo === 'vuelo',
  )

  const others = form.servicios.filter(
    s => s.tipo !== 'vuelo',
  )

  const minimum = tipo === 'solo_ida' ? 1 : 2

  while (flights.length < minimum) {
    const previous = flights.at(-1)
    const next = nuevoServicio('vuelo', form.viajeros)

    if (previous) {
      next.ciudad_origen = previous.ciudad_destino
      next.pais_origen = previous.pais_destino
    }

    flights.push(next)
  }

  if (tipo === 'ida_vuelta' && flights.length === 2) {
    const [outbound, inbound] = flights

    flights[1] = {
      ...inbound,
      ciudad_origen: outbound.ciudad_destino,
      ciudad_destino: outbound.ciudad_origen,
      pais_origen: outbound.pais_destino,
      pais_destino: outbound.pais_origen,
    }
  }

  return {
    ...form,
    tipo_itinerario: tipo,
    servicios: [...flights, ...others],
  }
}

function validateStep(
  form: SolicitudForm,
  step: number,
): string {
  if (step === 0) {
    if (!form.proyecto_id)
      return 'Selecciona el proyecto asociado al viaje.'

    if (!form.viajeros.length)
      return 'Agrega al menos un viajero.'

    return ''
  }

  const flights = form.servicios.filter(
    s => s.tipo === 'vuelo',
  )

  if (step === 1) {
    for (const [i, flight] of flights.entries()) {
      const name = `vuelo ${i + 1}`

      if (
        !flight.ciudad_origen.trim() ||
        !flight.ciudad_destino.trim()
      ) {
        return `Completa el origen y destino del ${name}.`
      }

      if (
        flight.ciudad_origen.trim().toLowerCase() ===
        flight.ciudad_destino.trim().toLowerCase() &&
        flight.pais_origen === flight.pais_destino
      ) {
        return `El origen y destino del ${name} deben ser diferentes.`
      }

      if (!flight.fecha_inicio)
        return `Selecciona la fecha del ${name}.`

      if (!flight.viajeros.length)
        return `Asigna viajeros al ${name}.`
    }

    for (const traveler of form.viajeros) {
      const assigned = flights.filter(f =>
        f.viajeros.some(a =>
          a.empleado_id === traveler.empleado_id,
        ),
      )

      const minimum =
        form.tipo_itinerario === 'ida_vuelta' ? 2 : 1

      if (assigned.length < minimum) {
        return `${traveler.nombre} necesita al menos ${minimum} vuelo(s).`
      }

      if (
        form.tipo_itinerario === 'solo_ida' &&
        assigned.length !== 1
      ) {
        return `Revisa los vuelos de ${traveler.nombre}.`
      }

      if (form.tipo_itinerario === 'ida_vuelta') {
        const validReturn = assigned.some(outbound =>
          assigned.some(inbound =>
            outbound.id !== inbound.id &&
            outbound.ciudad_origen.trim().toLowerCase() ===
              inbound.ciudad_destino.trim().toLowerCase() &&
            outbound.ciudad_destino.trim().toLowerCase() ===
              inbound.ciudad_origen.trim().toLowerCase() &&
            outbound.pais_origen === inbound.pais_destino &&
            outbound.pais_destino === inbound.pais_origen &&
            outbound.fecha_inicio <= inbound.fecha_inicio,
          ),
        )

        if (!validReturn) {
          return `Revisa la ida y el regreso de ${traveler.nombre}.`
        }
      }
    }
  }

  if (step === 2) {
    const hotels = form.servicios.filter(
      s => s.tipo === 'hotel',
    )

    for (const [i, hotel] of hotels.entries()) {
      const name = `alojamiento ${i + 1}`

      if (!hotel.ciudad_destino.trim())
        return `Selecciona la ciudad del ${name}.`

      if (!hotel.fecha_inicio || !hotel.fecha_fin)
        return `Completa las fechas del ${name}.`

      if (hotel.fecha_fin <= hotel.fecha_inicio)
        return `La salida del ${name} debe ser posterior a la entrada.`

      if (!hotel.tipo_habitacion)
        return `Selecciona el tipo de habitación del ${name}.`

      if (
        !Number.isInteger(Number(hotel.cantidad_habitaciones)) ||
        Number(hotel.cantidad_habitaciones) < 1
      ) {
        return `Indica una cantidad válida de habitaciones para el ${name}.`
      }

      if (!hotel.viajeros.length)
        return `Asigna viajeros al ${name}.`
    }
  }

  if (step === 3) {
    if (!form.modalidad_movilidad)
      return 'Selecciona cómo te desplazarás.'

    const drivers = form.servicios.filter(s =>
      s.tipo === 'traslado' &&
      s.tipo_transporte === 'transporte_autorizado'
    )

    if (
      form.modalidad_movilidad !== 'autogestionada' &&
      drivers.length === 0
    ) {
      return 'Agrega al menos un traslado con conductor.'
    }

    if (
      form.modalidad_movilidad === 'autogestionada' &&
      form.servicios.some(s => s.tipo === 'traslado')
    ) {
      return 'Revisa los traslados registrados.'
    }

    const transfers = form.servicios.filter(
      s => s.tipo === 'traslado',
    )

    for (const [i, transfer] of transfers.entries()) {
      const name = `traslado ${i + 1}`

      if (
        !transfer.ciudad_origen.trim() ||
        !transfer.ciudad_destino.trim()
      ) {
        return `Completa las ciudades del ${name}.`
      }

      if (!transfer.sentido_traslado || !transfer.tipo_transporte)
        return `Selecciona el sentido y transporte del ${name}.`

      if (!transfer.fecha_inicio || !transfer.hora_inicio)
        return `Completa la fecha y hora del ${name}.`

      if (
        !transfer.direccion_recogida.trim() ||
        !transfer.direccion_destino.trim()
      ) {
        return `Completa los puntos de recogida y destino del ${name}.`
      }

      if (!transfer.viajeros.length)
        return `Asigna viajeros al ${name}.`
    }
  }

  return ''
}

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

  useEffect(() => {
    window.scrollTo({ top: 0, behavior: 'instant' })
  }, [step])

  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [online, setOnline] = useState(navigator.onLine)

  useEffect(() => {
    const updateConnection = () => setOnline(navigator.onLine)

    window.addEventListener('online', updateConnection)
    window.addEventListener('offline', updateConnection)

    return () => {
      window.removeEventListener('online', updateConnection)
      window.removeEventListener('offline', updateConnection)
    }
  }, [])
  const [savedAt, setSavedAt] = useState('')
  const [projectSearch, setProjectSearch] = useState('')
  const [projectOpen, setProjectOpen] = useState(false)
  const [projectLabel, setProjectLabel] = useState('')
  const [employeeOpen, setEmployeeOpen] = useState(false)

  const [employeeSearch, setEmployeeSearch] = useState('')

  const [form, setForm] = useState<SolicitudForm>(initialRequest?.form ?? {
    proyecto_id: '',
    tipo_itinerario: 'solo_ida',
    comentarios: '',
    modalidad_movilidad: null,
    viajeros: [{
      empleado_id: user.empleado_id,
      nombre: user.nombre,
      observaciones: '',
    }],
    servicios: [],
  })

  const serialized = JSON.stringify(form)
  const [savedSnapshot, setSavedSnapshot] = useState(
    () => JSON.stringify(form),
  )
  const dirty = serialized !== savedSnapshot
  const allowNavigation = useRef(false)

  const blocker = useBlocker(({ currentLocation, nextLocation }) =>
    !allowNavigation.current &&
    (dirty || busy) &&
    (
      currentLocation.pathname !== nextLocation.pathname ||
      currentLocation.search !== nextLocation.search
    ),
  )

  useEffect(() => {
    function protectLogout(event: Event) {
      if (busy) {
        event.preventDefault()
        toast.info('Espera a que termine el guardado.')
        return
      }

      if (dirty && !window.confirm(
        'Tienes cambios sin guardar. ¿Deseas cerrar sesión?',
      )) {
        event.preventDefault()
      }
    }

    window.addEventListener(
      'oval-travel:before-logout',
      protectLogout,
    )

    return () => window.removeEventListener(
      'oval-travel:before-logout',
      protectLogout,
    )
  }, [dirty, busy])

  useEffect(() => {
    if (blocker.state !== 'blocked') return

    if (busy) {
      blocker.reset()
      toast.info('Espera a que termine el guardado.')
      return
    }

    if (!dirty || window.confirm(
      'Tienes cambios sin guardar. ¿Deseas salir del formulario?',
    )) {
      blocker.proceed()
    } else {
      blocker.reset()
    }
  }, [blocker, busy, dirty])

  useEffect(() => {
    if (!dirty && !busy) return

    function preventLoss(event: BeforeUnloadEvent) {
      event.preventDefault()
      event.returnValue = ''
    }

    window.addEventListener('beforeunload', preventLoss)
    return () =>
      window.removeEventListener('beforeunload', preventLoss)
  }, [dirty, busy])

  const savedTravelers = (
    JSON.parse(savedSnapshot) as SolicitudForm
  ).viajeros.map(v => v.empleado_id)

  const [requestId, setRequestId] = useState(
    initialRequest?.id,
  )

  const preferences = useQuery({
    queryKey: [
      'request-preferences',
      user.usuario_id,
      requestId,
      savedTravelers,
    ],
    queryFn: () => travelService.preferencias(
      requestId!,
      savedTravelers,
    ),
    enabled: !!requestId && savedTravelers.length > 0 && !busy,
  })

  const projects = useQuery({
    queryKey: ['eligible-projects', user.usuario_id, projectSearch],
    queryFn: () => travelService.proyectos(projectSearch),
  })

  const employees = useQuery({
    queryKey: ['eligible-employees', user.usuario_id, employeeSearch],
    queryFn: () => travelService.colaboradores(employeeSearch),
  })

  function changeItinerary(
    tipo: SolicitudForm['tipo_itinerario'],
  ) {
    if (tipo === form.tipo_itinerario) return

    setForm(f => prepareFlights(f, tipo))
  }

  function updateService(value: SolicitudForm['servicios'][number]) {
    setForm(f => {
      const services = f.servicios.map(
        item => item.id === value.id ? value : item,
      )

      if (
        value.tipo === 'vuelo' &&
        f.tipo_itinerario === 'ida_vuelta'
      ) {
        const flights = services.filter(
          item => item.tipo === 'vuelo',
        )

        if (flights.length === 2) {
          const [outbound, inbound] = flights

          return {
            ...f,
            servicios: services.map(item =>
              item.id === inbound.id
                ? {
                    ...item,
                    ciudad_origen: outbound.ciudad_destino,
                    ciudad_destino: outbound.ciudad_origen,
                    pais_origen: outbound.pais_destino,
                    pais_destino: outbound.pais_origen,
                  }
                : item,
            ),
          }
        }
      }

      return { ...f, servicios: services }
    })
  }

  function personalizeService(
    serviceId: string,
    travelerId: string,
  ) {
    setForm(f => {
      const source = f.servicios.find(
        item => item.id === serviceId,
      )

      if (!source || source.viajeros.length < 2)
        return f

      const assignment = source.viajeros.find(
        item => item.empleado_id === travelerId,
      )

      if (!assignment) return f

      const remaining = source.viajeros.filter(
        item => item.empleado_id !== travelerId,
      )

      const variant = {
        ...source,
        id: crypto.randomUUID(),
        viajeros: [{ ...assignment }],
      }

      const originalService = {
        ...source,
        viajeros: remaining,
      }

      if (source.tipo === 'hotel') {
        const capacity =
          ['Doble', 'Twin'].includes(source.tipo_habitacion)
            ? 2 : 1

        variant.cantidad_habitaciones = '1'
        originalService.cantidad_habitaciones = String(
          Math.max(1, Math.ceil(remaining.length / capacity)),
        )
      }

      return {
        ...f,
        servicios: f.servicios.flatMap(item =>
          item.id === serviceId
            ? [originalService, variant]
            : [item],
        ),
      }
    })
  }

  function consolidateFlights() {
    setForm(f => {
      const flights = f.servicios.filter(
        item => item.tipo === 'vuelo',
      )
      const others = f.servicios.filter(
        item => item.tipo !== 'vuelo',
      )

      const grouped: typeof flights = []

      for (const flight of flights) {
        const { id, viajeros, ...details } = flight
        const signature = JSON.stringify(details)

        const existing = grouped.find(item => {
          const {
            id: existingId,
            viajeros: existingTravelers,
            ...existingDetails
          } = item

          return existingId !== id &&
            existingTravelers.every(a =>
              !viajeros.some(b =>
                a.empleado_id === b.empleado_id,
              ),
            ) &&
            JSON.stringify(existingDetails) === signature
        })

        if (existing && flight.fecha_inicio) {
          existing.viajeros = [
            ...existing.viajeros,
            ...viajeros,
          ]
        } else {
          grouped.push({
            ...flight,
            viajeros: [...viajeros],
          })
        }
      }

      return {
        ...f,
        servicios: [...grouped, ...others],
      }
    })
  }

  function addService(tipo: TipoServicio) {
    setForm(f => ({
      ...f,
      servicios: [
        ...f.servicios,
        {
          ...nuevoServicio(tipo, f.viajeros),
          ...(tipo === 'traslado'
            ? { tipo_transporte: 'transporte_autorizado' }
            : {}),
        },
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

  const persist = useCallback(async (send = false) => {
    if (lock.current) return false

    if (!navigator.onLine) {
      setError(
        'No tienes conexión. Tus cambios siguen en el formulario.',
      )
      return false
    }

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
          p_modalidad_movilidad:
            form.modalidad_movilidad ?? null,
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
        setSavedSnapshot(JSON.stringify(form))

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

      const itinerary = await travelService.guardarBorradorCompleto({
        p_solicitud_id: draft.current.id,
        p_version: draft.current.version,
        p_proyecto_id: form.proyecto_id,
        p_tipo_itinerario: form.tipo_itinerario,
        p_comentarios: form.comentarios,
          p_modalidad_movilidad:
            form.modalidad_movilidad ?? null,
        p_viajeros: form.viajeros.map(v => ({
          empleado_id: v.empleado_id,
          observaciones: v.observaciones,
        })),
        p_servicios: JSON.parse(
          JSON.stringify(form.servicios),
        ) as Json,
      })

      if (!itinerary) {
        throw new Error('No se guardó la solicitud.')
      }

      draft.current.version = itinerary.version
      setRequestId(draft.current.id)
      setSavedSnapshot(JSON.stringify(form))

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

      if (
        !navigator.onLine ||
        /failed to fetch|networkerror|load failed/i.test(message)
      ) {
        setError(
          'No fue posible confirmar el guardado. ' +
          'Conserva este formulario abierto y verifica tu conexión. ' +
          'Puedes reintentar cuando se restablezca.',
        )
      } else {
        setError(message)
      }

      return false
    } finally {
      lock.current = false
      setBusy(false)
    }
  }, [form, editingPending, queryClient, user.usuario_id])

  useEffect(() => {
    if (
      editingPending ||
      !online ||
      !dirty ||
      busy ||
      error ||
      !form.proyecto_id ||
      !form.viajeros.length
    ) return

    const timer = window.setTimeout(() => {
      void persist()
    }, 2500)

    return () => window.clearTimeout(timer)
  }, [
    editingPending,
    online,
    dirty,
    busy,
    error,
    form,
    persist,
  ])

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
              {i < step ? "✓" : i + 1}
            </span>
            <span className="text-[10px] sm:text-xs">{label}</span>
          </button>
        ))}
      </nav>

      <fieldset data-travel-form="true" disabled={busy} className="min-w-0 space-y-4">
        {step === 0 && (
          <section className="ot-card space-y-5">
            <h2>Datos generales</h2>


            <div className="space-y-2">
              <div className="font-medium">Proyecto</div>

              <button
                type="button"
                className="ot-input w-full min-h-11 flex items-center justify-between text-left"
                aria-expanded={projectOpen}
                onClick={() => {
                  setProjectSearch('')
                  setProjectOpen(!projectOpen)
                }}
              >
                <span>
                  {(() => {
                    const p = projects.data?.find(
                      item => item.proyecto_id === form.proyecto_id,
                    )
                    return p
                      ? `${p.codigo} — ${p.nombre}`
                      : form.proyecto_id
                        ? projectLabel || 'Proyecto seleccionado'
                        : 'Seleccionar proyecto'
                  })()}
                </span>
                <span aria-hidden="true">⌄</span>
              </button>

              {projectOpen && (
                <div className="rounded-lg border p-3 space-y-2"
                  style={{ borderColor: 'var(--line)' }}>
                  <Field
                    label="Buscar proyecto"
                    placeholder="Código o nombre"
                    value={projectSearch}
                    onChange={e => setProjectSearch(e.target.value)}
                  />

                  {projects.isError && (
                    <QueryError retry={() => void projects.refetch()} />
                  )}

                  {projects.isFetching && (
                    <p className="ot-muted text-sm">
                      Buscando proyectos...
                    </p>
                  )}

                  <div className="max-h-56 overflow-auto space-y-1">
                    {(projects.data ?? []).map(p => (
                      <button
                        key={p.proyecto_id}
                        type="button"
                        className="w-full rounded-lg p-3 text-left text-sm"
                        onClick={() => {
                          setProjectLabel(`${p.codigo} — ${p.nombre}`)
                          setForm(f => ({
                            ...f,
                            proyecto_id: p.proyecto_id,
                          }))
                          setProjectSearch('')
                          setProjectOpen(false)
                        }}
                      >
                        {p.codigo} — {p.nombre}
                      </button>
                    ))}
                  </div>
                </div>
              )}
            </div>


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
                    onClick={() => changeItinerary(t.value)}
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
                  className="flex items-center justify-between rounded-lg border px-3 py-1"
                  style={{ borderColor: 'var(--line)' }}
                >
                  <div className="flex-1 min-w-0 pr-3 space-y-2">
                    <span>{v.nombre}</span>
                  </div>
                  <Button
                    onClick={() => removeTraveler(v.empleado_id)}
                    aria-label={`Retirar ${v.nombre}`}
                  >
                    <X size={16} />
                  </Button>
                </div>
              ))}


              <Button onClick={() => setEmployeeOpen(!employeeOpen)}>
                <Plus size={16} />
                {employeeOpen ? 'Cerrar búsqueda' : 'Agregar colaborador'}
              </Button>

              {employeeOpen && (
                <div className="space-y-2">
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
                        servicios: f.servicios.map(s =>
                          s.tipo === 'vuelo' &&
                          f.viajeros.every(v =>
                            s.viajeros.some(a =>
                              a.empleado_id === v.empleado_id,
                            ),
                          )
                            ? {
                                ...s,
                                viajeros: [
                                  ...s.viajeros,
                                  {
                                    empleado_id: e.id,
                                    observaciones: '',
                                  },
                                ],
                              }
                            : s,
                        ),
                      }))}
                    >
                      {e.nombre}
                      <Plus size={16} />
                    </button>
                  ))}
              </div>
                </div>
              )}

            </div>

          </section>
        )}

        {serviceType && (
          <>
            {serviceType === 'vuelo' && (
              <section className="ot-card space-y-3">
                <h3>Organiza los vuelos del equipo</h3>
                <p className="ot-muted text-sm">
                  Si todos viajan juntos, utiliza los mismos vuelos.
                  Si alguien tiene otras fechas o rutas, personaliza
                  su itinerario desde la tarjeta correspondiente.
                </p>

              </section>
            )}

            {serviceType === 'hotel' && (
              <section className="ot-card space-y-2">
                <h3>¿Dónde se hospedarán?</h3>
                <p className="ot-muted text-sm">
                  Agrega los alojamientos necesarios. Puedes
                  personalizar las fechas de cada viajero.
                  Si no necesitas hotel, continúa.
                </p>
              </section>
            )}

            {serviceType === 'traslado' && (
              <section className="ot-card space-y-3">
                <h3>¿Cómo te desplazarás?</h3>

                <div className="grid sm:grid-cols-3 gap-3">
                  {([
                    [
                      'autogestionada',
                      'Uber / Cabify',
                      'Gestionaré mis desplazamientos directamente.',
                    ],
                    [
                      'conductor',
                      'Solicitar conductor',
                      'Oval coordinará mis traslados.',
                    ],
                    [
                      'mixta',
                      'Ambas opciones',
                      'Combinaré ambas modalidades.',
                    ],
                  ] as const).map(([value, label, description]) => (
                    <button
                      key={value}
                      type="button"
                      aria-pressed={form.modalidad_movilidad === value}
                      className="rounded-xl border p-4 text-left space-y-2"
                      style={{
                        borderColor:
                          form.modalidad_movilidad === value
                            ? 'var(--accent)' : 'var(--line)',
                        background:
                          form.modalidad_movilidad === value
                            ? 'var(--accent-soft)' : 'var(--surface)',
                      }}
                      onClick={() => {
                        if (
                          value === 'autogestionada' &&
                          form.servicios.some(s => s.tipo === 'traslado')
                        ) {
                          if (!window.confirm(
                            'Se retirarán los traslados registrados. ¿Continuar?'
                          )) return
                        }

                        setForm(f => ({
                          ...f,
                          modalidad_movilidad: value,
                          servicios: value === 'autogestionada'
                            ? f.servicios.filter(s => s.tipo !== 'traslado')
                            : f.servicios,
                        }))
                      }}
                    >
                      <div className="font-semibold">{label}</div>
                      <p className="ot-muted text-sm">{description}</p>
                    </button>
                  ))}
                </div>

                {form.modalidad_movilidad === 'autogestionada' && (
                  <p className="ot-muted text-sm">
                    No necesitas solicitar una reserva de transporte.
                  </p>
                )}

                {(form.modalidad_movilidad === 'conductor' ||
                  form.modalidad_movilidad === 'mixta') && (
                  <Button onClick={() => addService('traslado')}>
                    <Plus size={16} />
                    Agregar traslado con conductor
                  </Button>
                )}
              </section>
            )}

            {form.servicios
              .filter(s => s.tipo === serviceType)
              .map((s, i) => (
                <ServiceEditor
                  key={s.id}
                  servicio={s}
                  viajeros={form.viajeros}
                  preferencias={preferences.data ?? []}
                  flights={form.servicios.filter(
                    item => item.tipo === 'vuelo',
                  )}
                  index={i}
                  title={
                    serviceType === 'vuelo'
                      ? `${s.ciudad_origen || 'Origen'} → ${s.ciudad_destino || 'Destino'}`
                      : undefined
                  }
                  lockedRoute={
                    serviceType === 'vuelo' &&
                    form.tipo_itinerario === 'ida_vuelta' &&
                    form.servicios.filter(
                      item => item.tipo === 'vuelo',
                    ).length === 2 &&
                    i === 1
                  }
                  removable={
                    serviceType !== 'vuelo' ||
                    form.servicios.filter(
                      item => item.tipo === 'vuelo',
                    ).length >
                      (form.tipo_itinerario === 'ida_vuelta' ? 2 : 1)
                  }
                  onPersonalize={id =>
                    personalizeService(s.id, id)
                  }
                  onChange={updateService}
                  onRemove={() => setForm(f => ({
                    ...f,
                    servicios: f.servicios.filter(
                      item => item.id !== s.id,
                    ),
                  }))}
                />
              ))}

            {(
              serviceType === 'hotel' ||
              (
                serviceType === 'vuelo'
              )
            ) && (
              <Button onClick={() => addService(serviceType)}>
                <Plus size={17} />
                {serviceType === 'vuelo'
                  ? 'Agregar trayecto'
                  : 'Agregar alojamiento'}
              </Button>
            )}

            {serviceType !== 'vuelo' && (
              <p className="ot-muted">
                Esta etapa es opcional.
              </p>
            )}
          </>
        )}

        {step === 4 && (
          <RequestReview
            form={form}
            projectName={
              projects.data?.find(
                project => project.proyecto_id === form.proyecto_id,
              )?.nombre
            }
            preferencias={preferences.data ?? []}
            onEdit={setStep}
            editingPending={editingPending}
          />
        )}

        <style>{`
          [data-travel-form] select {
            min-height: 44px;
            padding: 10px 12px;
            font-size: 14px;
            border-radius: 8px;
            box-sizing: border-box;
          }
          [data-travel-form] details > summary {
            cursor: pointer;
          }
        `}</style>
</fieldset>

      {!online && (
        <div className="ot-error" role="status">
          Sin conexión. Conserva esta página abierta para no
          perder los cambios pendientes.
        </div>
      )}

      {error && (
        <div className="ot-error space-y-3" role="alert">
          <p>{error}</p>

          <div className="flex flex-wrap gap-2">
            {!editingPending && (
              <Button
                disabled={busy || !online}
                onClick={() => void persist()}
              >
                Reintentar guardado
              </Button>
            )}

            <Button
              disabled={busy}
              onClick={() => setError('')}
            >
              Continuar editando
            </Button>
          </div>
        </div>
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
            : dirty
              ? error
                ? 'Cambios pendientes · Guardado no completado'
                : editingPending
                  ? 'Cambios pendientes de confirmar'
                  : 'Cambios pendientes de guardar'
              : savedAt
                ? `Guardado a las ${savedAt}`
                : initialRequest
                  ? 'Sin cambios pendientes'
                  : 'Nuevo formulario'}
        </span>

        {step < 4 ? (
          <Button
            variant="primary"
            disabled={busy}
            onClick={async () => {
              const validation = validateStep(form, step)

              if (validation) {
                toast.error(validation)
                return
              }

              if (editingPending || await persist()) {
                if (step === 0) {
                  setForm(f =>
                    prepareFlights(f, f.tipo_itinerario),
                  )
                }


                  if (step === 1) consolidateFlights()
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
              for (let i = 0; i < 4; i++) {
                const validation = validateStep(form, i)

                if (validation) {
                  setStep(i)
                  toast.error(validation)
                  return
                }
              }

              if (await persist(true)) {
                allowNavigation.current = true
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
