import { supabase } from '../../lib/supabase'
import { queryClient } from '../../lib/query-client'

export const authService = {
  async login(email: string, password: string) {
    const { error } = await supabase.auth.signInWithPassword({
      email: email.trim().toLowerCase(),
      password,
    })
    if (error) throw error
  },

  async register(email: string, password: string) {
    const { error } = await supabase.auth.signUp({
      email: email.trim().toLowerCase(),
      password,
      options: {
        emailRedirectTo: window.location.origin + '/',
      },
    })
    if (error) throw error
  },

  async recover(email: string) {
    const { error } = await supabase.auth.resetPasswordForEmail(
      email.trim().toLowerCase(),
      {
        redirectTo: window.location.origin + '/restablecer',
      }
    )
    if (error) throw error
  },

  async updatePassword(password: string) {
    const { error } = await supabase.auth.updateUser({ password })
    if (error) throw error
  },

  async logout() {
    const { error } = await supabase.auth.signOut({ scope: 'local' })
    if (error) throw error
    queryClient.clear()
  },
}
