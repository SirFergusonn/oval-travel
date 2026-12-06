import { ESTADOS_SOLICITUD } from '../../config/travel'
import type { EstadoSolicitud } from '../../services/travel.service'

const colors: Record<EstadoSolicitud, string> = {
  borrador: 'var(--muted)',
  pendiente: 'var(--warn)',
  en_gestion: 'var(--accent)',
  confirmada: 'var(--good)',
  cancelada: 'var(--bad)',
}

export function StatusBadge({
  estado,
}: {
  estado: EstadoSolicitud
}) {
  return (
    <span
      className="inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-xs font-medium whitespace-nowrap"
      style={{
        color: colors[estado],
        borderColor: 'var(--line)',
      }}
    >
      <span
        className="w-1.5 h-1.5 rounded-full"
        style={{ background: colors[estado] }}
      />
      {ESTADOS_SOLICITUD[estado].label}
    </span>
  )
}
