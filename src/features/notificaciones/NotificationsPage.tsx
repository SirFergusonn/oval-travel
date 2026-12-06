import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Bell, CheckCheck, Check, CalendarDays, FileText } from 'lucide-react'
import { toast } from 'sonner'
import { notificationService } from '../../services/notification.service'
import { PageHeader } from '../../components/ui/PageHeader'
import { Button } from '../../components/ui/Button'
import { EmptyState } from '../../components/ui/EmptyState'
import { QueryError } from '../../components/ui/QueryError'
import { Pagination } from '../../components/ui/Pagination'
import type { CorporateUser } from '../auth/auth.types'

const PAGE_SIZE = 20

export function NotificationsPage({
  user,
}: {
  user: CorporateUser
}) {
  const [unreadOnly, setUnreadOnly] = useState(false)
  const [page, setPage] = useState(0)
  const queryClient = useQueryClient()

  const notifications = useQuery({
    queryKey: [
      'notifications',
      user.usuario_id,
      unreadOnly,
      page,
    ],
    queryFn: () => notificationService.listar(
      unreadOnly,
      PAGE_SIZE,
      page * PAGE_SIZE,
    ),
  })

  const count = useQuery({
    queryKey: ['notifications-count', user.usuario_id],
    queryFn: notificationService.contar,
    refetchInterval: 60_000,
  })

  const markRead = useMutation({
    mutationFn: (id: string) =>
      notificationService.marcarLeida(id),
    onSuccess: refresh,
    onError: () => {
      toast.error('No fue posible actualizar la notificación.')
    },
  })

  const markAll = useMutation({
    mutationFn: notificationService.marcarTodas,
    onSuccess: async () => {
      await refresh()
      toast.success('Notificaciones actualizadas.')
    },
    onError: () => {
      toast.error('No fue posible actualizar las notificaciones.')
    },
  })

  async function refresh() {
    setPage(0)
    await Promise.all([
      queryClient.invalidateQueries({
        queryKey: ['notifications', user.usuario_id],
      }),
      queryClient.invalidateQueries({
        queryKey: ['notifications-count', user.usuario_id],
      }),
    ])
  }

  const rows = notifications.data ?? []
  const busy = markRead.isPending || markAll.isPending

  return (
    <div>
      <PageHeader
        section="Espacio personal"
        title="Notificaciones"
        description="Consulta las novedades de tus viajes y documentos."
        actions={
          <Button
            disabled={busy || !count.data}
            onClick={() => markAll.mutate()}
          >
            <CheckCheck size={17} />
            Marcar todas como leídas
          </Button>
        }
      />

      <div className="flex flex-wrap gap-2 mb-5">
        <Button
          variant={!unreadOnly ? 'primary' : 'secondary'}
          onClick={() => {
            setUnreadOnly(false)
            setPage(0)
          }}
        >
          Todas
        </Button>
        <Button
          variant={unreadOnly ? 'primary' : 'secondary'}
          onClick={() => {
            setUnreadOnly(true)
            setPage(0)
          }}
        >
          Sin leer {count.data !== undefined && `(${count.data})`}
        </Button>
      </div>

      {notifications.isPending ? (
        <div className="ot-card ot-muted" role="status">
          Cargando notificaciones…
        </div>
      ) : notifications.isError ? (
        <QueryError retry={() => void notifications.refetch()} />
      ) : rows.length === 0 ? (
        <EmptyState
          title="No hay notificaciones"
          description={
            unreadOnly
              ? 'Estás al día con tus notificaciones.'
              : 'Las novedades de tus viajes aparecerán aquí.'
          }
          action={page > 0 ? (
            <Button onClick={() => setPage(0)}>
              Volver a la primera página
            </Button>
          ) : undefined}
        />
      ) : (
        <div className="flex flex-col gap-3">
          {rows.map(item => {
            const Icon = item.tipo.startsWith('documento')
              ? FileText
              : item.tipo === 'viaje_proximo'
                ? CalendarDays
                : Bell

            return (
              <article
                key={item.notificacion_id}
                className="ot-card flex items-start gap-3"
                style={{
                  borderLeft: !item.leida_at
                    ? '3px solid var(--accent)'
                    : undefined,
                }}
              >
                <div
                  className="p-3 rounded-lg shrink-0"
                  style={{
                    background: 'var(--accent-soft)',
                    color: 'var(--accent)',
                  }}
                >
                  <Icon size={19} />
                </div>

                <div className="flex-1 min-w-0">
                  <div className="font-semibold">
                    {item.titulo}
                  </div>
                  <p className="ot-muted mt-1 break-words">
                    {item.mensaje}
                  </p>
                  <time
                    dateTime={item.created_at}
                    className="ot-muted text-xs block mt-2"
                  >
                    {new Date(item.created_at).toLocaleString(
                      'es-CO',
                      {
                        timeZone: 'America/Bogota',
                        dateStyle: 'medium',
                        timeStyle: 'short',
                      },
                    )}
                  </time>

                  {!item.leida_at && (
                    <button
                      type="button"
                      className="ot-link text-xs mt-3 inline-flex items-center gap-1"
                      disabled={busy}
                      onClick={() =>
                        markRead.mutate(item.notificacion_id)
                      }
                    >
                      <Check size={14} />
                      Marcar como leída
                    </button>
                  )}
                </div>

                {!item.leida_at && (
                  <span
                    className="w-2 h-2 rounded-full mt-2 shrink-0"
                    style={{ background: 'var(--accent)' }}
                    aria-label="Sin leer"
                  />
                )}
              </article>
            )
          })}

          <Pagination
            page={page}
            pageSize={PAGE_SIZE}
            total={rows[0]?.total_resultados ?? 0}
            onChange={setPage}
          />
        </div>
      )}
    </div>
  )
}
