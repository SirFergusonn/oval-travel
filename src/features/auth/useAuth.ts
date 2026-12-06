import { useEffect, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import type { Session } from '@supabase/supabase-js'
import { supabase } from '../../lib/supabase'
import { queryClient } from '../../lib/query-client'

export function useAuth() {
  const [session, setSession] = useState<Session | null>(null)
  const [initializing, setInitializing] = useState(true)
  const [sessionError, setSessionError] = useState(false)
  const [recovering, setRecovering] = useState(false)

  useEffect(() => {
    let active = true
    let eventReceived = false
    let previousId: string | undefined

    const { data: { subscription } } =
      supabase.auth.onAuthStateChange((event, next) => {
        if (!active) return
        eventReceived = true

        if (previousId !== next?.user.id || event === 'SIGNED_OUT') {
          queryClient.clear()
        }

        previousId = next?.user.id

        if (event === 'PASSWORD_RECOVERY') setRecovering(true)
        if (event === 'SIGNED_OUT') setRecovering(false)

        setSession(next)
        setSessionError(false)
        setInitializing(false)
      })

    void supabase.auth.getSession().then(({ data, error }) => {
      if (!active || eventReceived) return
      previousId = data.session?.user.id
      setSession(data.session)
      setSessionError(Boolean(error))
      setInitializing(false)
    }).catch(() => {
      if (active && !eventReceived) {
        setSessionError(true)
        setInitializing(false)
      }
    })

    return () => {
      active = false
      subscription.unsubscribe()
    }
  }, [])

  const profile = useQuery({
    queryKey: ['corporate-session', session?.user.id],
    enabled: Boolean(session) && !recovering,
    staleTime: 0,
    refetchInterval: 60_000,
    queryFn: async () => {
      const { data, error } = await supabase.rpc('mi_sesion')
      if (error) throw error
      const user = data?.[0] ?? null
      if (user && user.usuario_id !== session?.user.id) {
        throw new Error('Identidad de sesión inválida')
      }
      return user
    },
  })

  return {
    session,
    user: profile.data ?? null,
    loading: initializing || (
      Boolean(session) && !recovering && profile.isPending
    ),
    error: sessionError || profile.isError,
    recovering,
    finishRecovery: () => setRecovering(false),
    refresh: profile.refetch,
  }
}
