import { useRef } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Camera, Trash2 } from 'lucide-react'
import { toast } from 'sonner'
import { UserAvatar } from '../../components/shared/UserAvatar'
import { useAvatar } from '../../components/shared/useAvatar'
import { avatarService } from '../../services/avatar.service'
import type { CorporateUser } from '../auth/auth.types'
import { errorMessage } from '../viajes/trip-detail'

export function ProfileAvatar({ user }: { user: CorporateUser }) {
  const input = useRef<HTMLInputElement>(null)
  const queryClient = useQueryClient()
  const avatar = useAvatar(user.usuario_id)

  const refresh = () =>
    queryClient.invalidateQueries({
      queryKey: ['avatar', user.usuario_id],
    })

  const upload = useMutation({
    mutationFn: (file: File) =>
      avatarService.subir(user.usuario_id, file),
    onSuccess: async () => {
      await refresh()
      toast.success('Foto de perfil actualizada.')
    },
    onError: error => toast.error(errorMessage(error)),
  })

  const remove = useMutation({
    mutationFn: () => avatarService.eliminar(user.usuario_id),
    onSuccess: async () => {
      await refresh()
      toast.success('Foto de perfil eliminada.')
    },
    onError: error => toast.error(errorMessage(error)),
  })

  const busy = upload.isPending || remove.isPending

  return (
    <div className="flex items-center gap-4 py-3">
      <UserAvatar
        userId={user.usuario_id}
        name={user.nombre}
        className="w-20 h-20 text-2xl"
      />

      <div className="space-y-2">
        <div className="font-semibold">Foto de perfil</div>

        <div className="ot-muted text-xs">
          Personaliza tu cuenta de Oval Mobility.
        </div>

        <input
          ref={input}
          type="file"
          accept="image/jpeg,image/png,image/webp"
          className="hidden"
          onChange={e => {
            const file = e.target.files?.[0]
            e.target.value = ''
            if (file) upload.mutate(file)
          }}
        />

        <div className="flex flex-wrap items-center gap-3">
          <button
            type="button"
            disabled={busy || avatar.isPending}
            onClick={() => input.current?.click()}
            className="inline-flex items-center gap-2 text-sm font-semibold disabled:opacity-50"
          >
            <Camera size={16} />
            {upload.isPending
              ? 'Guardando...'
              : avatar.data
                ? 'Cambiar foto'
                : 'Subir foto'}
          </button>

          {avatar.data && (
            <button
              type="button"
              disabled={busy}
              onClick={() => remove.mutate()}
              className="inline-flex items-center gap-1 text-sm text-red-500 disabled:opacity-50"
            >
              <Trash2 size={15} />
              Eliminar
            </button>
          )}
        </div>

        <div className="ot-muted text-xs">
          JPG, PNG o WebP.
        </div>

        {avatar.isError && (
          <p className="ot-muted text-xs">
            No se pudo consultar la fotografía.
          </p>
        )}
      </div>
    </div>
  )
}
