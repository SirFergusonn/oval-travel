import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { Plus, Plane, ArrowRight } from 'lucide-react'
import { Card } from '../../components/ui/Card'
import { Button } from '../../components/ui/Button'
import { supabase } from '../../lib/supabase'
import type { CorporateUser } from '../auth/auth.types'
import { canManage } from '../../config/navigation'

export function Dashboard({ user }: { user: CorporateUser }) {
  const personal = useQuery({
    queryKey: ['dashboard-personal', user.usuario_id],
    queryFn: async () => {
      const { data, error } = await supabase.rpc('resumen_mis_viajes')
      if (error) throw error
      return data
    },
  })

  const admin = useQuery({
    queryKey: ['dashboard-admin', user.usuario_id],
    enabled: canManage(user.rol),
    queryFn: async () => {
      const { data, error } = await supabase.rpc('resumen_operativo_admin')
      if (error) throw error
      return data
    },
  })

  function metric(data: unknown, key: string) {
    if (!data || typeof data !== 'object' || Array.isArray(data)) return '—'
    const value = (data as Record<string, unknown>)[key]
    return typeof value === 'number' ? value : '—'
  }

  const personalMetrics = [
    { label: 'Próximos viajes', key: 'viajes_proximos' },
    { label: 'Pendientes', key: 'pendientes' },
    { label: 'En gestión', key: 'en_gestion' },
    { label: 'Borradores', key: 'borradores' },
  ]

  const adminMetrics = [
    { label: 'Pendientes', key: 'pendientes' },
    { label: 'En gestión', key: 'en_gestion' },
    { label: 'Sin asignar', key: 'sin_asignar' },
    { label: 'Requieren atención', key: 'requieren_atencion' },
  ]

  return (
    <div className="flex flex-col gap-6">
      <header className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <div className="ot-kicker mb-2">Espacio de trabajo / Inicio</div>
          <h1>Hola, {user.nombre.split(' ')[0]}</h1>
          <p className="ot-muted mt-1">
            Gestiona tus desplazamientos corporativos.
          </p>
        </div>

        <Link to="/solicitudes/nueva" className="ot-btn primary">
          <Plus size={17} /> Nueva solicitud
        </Link>
      </header>

      {canManage(user.rol) && (
        <section className="flex flex-col gap-3">
          <div className="flex items-center justify-between gap-2">
            <h2>Gestión operativa</h2>
            <Link to="/gestion" className="ot-link flex items-center gap-2 text-sm">
              Bandeja <ArrowRight size={15} />
            </Link>
          </div>

          {admin.isError && (
            <div className="ot-error flex flex-wrap items-center gap-3">
              No fue posible consultar el resumen operativo.
              <Button onClick={() => void admin.refetch()}>Reintentar</Button>
            </div>
          )}

          <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
            {adminMetrics.map(item => (
              <Card key={item.key}>
                <div className="ot-muted text-xs mb-2">{item.label}</div>
                <div className="text-3xl font-bold" style={{ fontFamily: 'Georgia' }}>
                  {admin.isPending || admin.isError ? '—' : metric(admin.data, item.key)}
                </div>
              </Card>
            ))}
          </div>
        </section>
      )}

      <section className="flex flex-col gap-3">
        <h2>Mis viajes</h2>

        {personal.isError && (
          <div className="ot-error flex flex-wrap items-center gap-3">
            No fue posible consultar tus viajes.
            <Button onClick={() => void personal.refetch()}>Reintentar</Button>
          </div>
        )}

        <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
          {personalMetrics.map(item => (
            <Card key={item.key}>
              <div className="ot-muted text-xs mb-2">{item.label}</div>
              <div className="text-3xl font-bold" style={{ fontFamily: 'Georgia' }}>
                {personal.isPending || personal.isError ? '—' : metric(personal.data, item.key)}
              </div>
            </Card>
          ))}
        </div>
      </section>

      <Card>
        <div className="flex items-start gap-4">
          <div className="p-3 rounded-lg"
            style={{ background: 'var(--accent-soft)', color: 'var(--accent)' }}>
            <Plane size={24} />
          </div>
          <div className="flex-1">
            <h3>Tu movilidad corporativa</h3>
            <p className="ot-muted mt-1 mb-4">
              Consulta tus solicitudes y los itinerarios de tus viajes.
            </p>
            <Link to="/viajes" className="ot-link inline-flex items-center gap-2">
              Ir a mis viajes <ArrowRight size={15} />
            </Link>
          </div>
        </div>
      </Card>
    </div>
  )
}
