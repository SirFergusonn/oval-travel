import { useQuery } from '@tanstack/react-query'
import { avatarService } from '../../services/avatar.service'

export function useAvatar(userId?: string) {
  return useQuery({
    queryKey: ['avatar', userId],
    queryFn: () => userId
      ? avatarService.obtener(userId)
      : Promise.resolve(null),
    enabled: !!userId,
    staleTime: 30 * 60 * 1000,
    refetchInterval: 45 * 60 * 1000,
    retry: false,
  })
}
