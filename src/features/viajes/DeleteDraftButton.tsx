import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Trash2 } from 'lucide-react'
import { toast } from 'sonner'
import { travelService } from '../../services/travel.service'

export function DeleteDraftButton({ id }: { id: string }) {
  const queryClient = useQueryClient()

  const deletion = useMutation({
    mutationFn: () => travelService.eliminarBorrador(id),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['my-trips'] }),
        queryClient.invalidateQueries({ queryKey: ['dashboard-personal'] }),
        queryClient.invalidateQueries({ queryKey: ['trip-detail'] }),
        queryClient.invalidateQueries({ queryKey: ['request-edit'] }),
      ])
      toast.success('Borrador eliminado.')
    },
    onError: () => {
      toast.error('No fue posible eliminar el borrador.')
    },
  })

  return (
    <button
      type="button"
      disabled={deletion.isPending}
      onClick={() => {
        if (window.confirm(
          '¿Deseas eliminar este borrador? Esta acción no se puede deshacer.',
        )) deletion.mutate()
      }}
      className="inline-flex items-center gap-2 px-3 py-2 text-sm text-red-600 dark:text-red-400 disabled:opacity-50"
    >
      <Trash2 size={15} />
      {deletion.isPending ? 'Eliminando…' : 'Eliminar borrador'}
    </button>
  )
}
