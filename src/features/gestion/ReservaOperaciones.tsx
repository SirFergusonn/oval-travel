import { useRef, useState } from 'react'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import { FileText, Upload, ExternalLink, Trash2 } from 'lucide-react'
import { toast } from 'sonner'
import { supabase } from '../../lib/supabase'

type Movimiento = 'devolucion' | 'penalidad' | 'ajuste'

function errorText(error: unknown) {
  if (error && typeof error === 'object' && 'message' in error) {
    return String(error.message)
  }
  return 'No fue posible completar la operación.'
}

export function ReservaOperaciones({
  reservaId,
  version,
  tipo,
  cancelada,
}: {
  reservaId: string
  version: number
  tipo: string
  cancelada: boolean
}) {
  const client = useQueryClient()
  const fileInput = useRef<HTMLInputElement>(null)
  const [busy, setBusy] = useState(false)
  const [showMovement, setShowMovement] = useState(false)
  const [movement, setMovement] = useState<Movimiento>('devolucion')
  const [amount, setAmount] = useState('')
  const [concept, setConcept] = useState('')
  const [reference, setReference] = useState('')
  const [movementKey, setMovementKey] = useState('')
  const [date, setDate] = useState(
    new Date().toLocaleDateString('en-CA', {
      timeZone: 'America/Bogota',
    })
  )

  const documents = useQuery({
    queryKey: ['gestion', 'adjuntos', reservaId],
    enabled: tipo !== 'traslado',
    queryFn: async () => {
      const { data, error } = await supabase.rpc(
        'listar_adjuntos_reserva',
        { p_reserva_id: reservaId }
      )
      if (error) throw error
      return data ?? []
    },
  })

  async function refresh() {
    await client.invalidateQueries({ queryKey: ['gestion'] })
  }

  async function upload(file: File) {
    if (busy) return

    if (!file.name.toLowerCase().endsWith('.pdf')) {
      toast.error('Selecciona un documento PDF.')
      return
    }

    if (!file.size || file.size > 20 * 1024 * 1024) {
      toast.error('El PDF debe pesar máximo 20 MB.')
      return
    }

    setBusy(true)

    try {
      const { data, error } = await supabase.rpc(
        'preparar_adjunto_reserva',
        {
          p_reserva_id: reservaId,
          p_nombre_archivo: file.name,
          p_tamano_bytes: file.size,
        }
      )

      if (error) throw error

      const prepared = data as unknown as {
        adjunto_id: string
        bucket: string
        ruta_storage: string
      }

      const result = await supabase.storage
        .from(prepared.bucket)
        .upload(prepared.ruta_storage, file, {
          contentType: 'application/pdf',
          upsert: false,
        })

      if (result.error) throw result.error

      const confirmed = await supabase.rpc(
        'confirmar_adjunto_reserva',
        { p_adjunto_id: prepared.adjunto_id }
      )

      if (confirmed.error) throw confirmed.error

      toast.success('Comprobante cargado correctamente.')
      await refresh()
    } catch (error) {
      toast.error(errorText(error))
    } finally {
      setBusy(false)
      if (fileInput.current) fileInput.current.value = ''
    }
  }

  async function openDocument(path: string) {
    const { data, error } = await supabase.storage
      .from('reservas-privadas')
      .createSignedUrl(path, 120)

    if (error || !data) {
      toast.error('No fue posible abrir el documento.')
      return
    }

    window.open(data.signedUrl, '_blank', 'noopener,noreferrer')
  }

  async function removeDocument(id: string) {
    const reason = window.prompt('Motivo del retiro del comprobante')

    if (!reason?.trim()) return

    setBusy(true)

    try {
      const { error } = await supabase.rpc(
        'retirar_adjunto_reserva',
        {
          p_adjunto_id: id,
          p_motivo: reason.trim(),
        }
      )

      if (error) throw error

      toast.success('Comprobante retirado.')
      await refresh()
    } catch (error) {
      toast.error(errorText(error))
    } finally {
      setBusy(false)
    }
  }

  async function saveMovement() {
    const numeric = Number(amount)

    if (!amount.trim() || !Number.isFinite(numeric) ||
        numeric === 0 || !concept.trim() || !date) {
      toast.error('Completa el valor, la fecha y el concepto.')
      return
    }

    const value =
      movement === 'devolucion' ? -Math.abs(numeric) :
      movement === 'penalidad' ? Math.abs(numeric) :
      numeric

    setBusy(true)

    try {
      const { error } = await supabase.rpc(
        'registrar_movimiento_financiero',
        {
          p_reserva_id: reservaId,
          p_version: version,
          p_clave_movimiento: movementKey,
          p_tipo: movement,
          p_valor_cop: value,
          p_fecha: date,
          p_concepto: concept.trim(),
          p_referencia_pago: reference.trim() || undefined,
        }
      )

      if (error) throw error

      toast.success('Movimiento financiero registrado.')
      setShowMovement(false)
      setAmount('')
      setConcept('')
      setReference('')
      await refresh()
    } catch (error) {
      toast.error(errorText(error))
      await refresh()
    } finally {
      setBusy(false)
    }
  }

  if (tipo === 'traslado') return null

  const field = 'w-full rounded-lg border p-3 bg-transparent text-sm'

  return (
    <div className="space-y-4 border-t pt-4"
      style={{ borderColor: 'var(--line)' }}>

      <div className="flex flex-wrap items-center justify-between gap-3">
        <h3 className="text-sm font-semibold">
          Comprobantes de reserva
        </h3>

        {!cancelada && (
          <button
            type="button"
            disabled={busy}
            className="ot-link inline-flex items-center gap-2 text-sm"
            onClick={() => fileInput.current?.click()}
          >
            <Upload size={15} />
            Cargar PDF
          </button>
        )}

        <input
          ref={fileInput}
          type="file"
          accept="application/pdf,.pdf"
          className="hidden"
          onChange={event => {
            const file = event.target.files?.[0]
            if (file) void upload(file)
          }}
        />
      </div>

      {documents.isPending && (
        <p className="ot-muted text-xs">Cargando comprobantes...</p>
      )}

      {documents.isError && (
        <p className="ot-error text-sm">
          {errorText(documents.error)}
        </p>
      )}

      {documents.isSuccess && !documents.data.length && (
        <p className="ot-muted text-xs">
          No hay comprobantes adjuntos.
        </p>
      )}

      {(documents.data ?? []).map(doc => (
        <div
          key={doc.adjunto_id}
          className="flex items-center gap-3 rounded-lg border p-3"
          style={{ borderColor: 'var(--line)' }}
        >
          <FileText size={18} />
          <span className="flex-1 truncate text-sm">
            {doc.nombre_archivo}
          </span>

          <button
            type="button"
            aria-label="Abrir comprobante"
            onClick={() => void openDocument(doc.ruta_storage)}
          >
            <ExternalLink size={16} />
          </button>

          <button
            type="button"
            disabled={busy}
            aria-label="Retirar comprobante"
            onClick={() => void removeDocument(doc.adjunto_id)}
          >
            <Trash2 size={16} />
          </button>
        </div>
      ))}

      <button
        type="button"
        className="ot-link text-sm"
        disabled={busy}
        onClick={() => {
          if (!showMovement) setMovementKey(crypto.randomUUID())
          setShowMovement(!showMovement)
        }}
      >
        {showMovement
          ? 'Cerrar movimiento financiero'
          : 'Registrar devolución, penalidad o ajuste'}
      </button>

      {showMovement && (
        <div className="rounded-lg border p-4 space-y-3"
          style={{ borderColor: 'var(--line)' }}>

          <label className="block text-sm space-y-1">
            <span>Tipo de movimiento</span>
            <select
              className={field}
              value={movement}
              onChange={e => setMovement(e.target.value as Movimiento)}
            >
              <option value="devolucion">Devolución</option>
              <option value="penalidad">Penalidad</option>
              <option value="ajuste">Ajuste</option>
            </select>
          </label>

          <div className="grid sm:grid-cols-2 gap-3">
            <label className="block text-sm space-y-1">
              <span>Valor (COP)</span>
              <input
                className={field}
                type="number"
                step="0.01"
                value={amount}
                onChange={e => setAmount(e.target.value)}
              />
            </label>

            <label className="block text-sm space-y-1">
              <span>Fecha</span>
              <input
                className={field}
                type="date"
                value={date}
                onChange={e => setDate(e.target.value)}
              />
            </label>
          </div>

          <p className="ot-muted text-xs">
            {movement === 'devolucion'
              ? 'La devolución disminuye el costo neto.'
              : movement === 'penalidad'
                ? 'La penalidad aumenta el costo neto.'
                : 'Usa un valor positivo o negativo según el ajuste.'}
          </p>

          <label className="block text-sm space-y-1">
            <span>Concepto</span>
            <input
              className={field}
              value={concept}
              onChange={e => setConcept(e.target.value)}
            />
          </label>

          <label className="block text-sm space-y-1">
            <span>Referencia de pago (opcional)</span>
            <input
              className={field}
              value={reference}
              onChange={e => setReference(e.target.value)}
            />
          </label>

          <button
            type="button"
            disabled={busy}
            className="rounded-lg px-4 py-2 text-sm text-white"
            style={{ background: 'var(--accent)' }}
            onClick={() => void saveMovement()}
          >
            {busy ? 'Guardando...' : 'Registrar movimiento'}
          </button>
        </div>
      )}
    </div>
  )
}
