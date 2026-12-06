import { supabase } from '../lib/supabase'
import type { Database } from '../types/database.types'

type Functions = Database['public']['Functions']

export type Notificacion =
  Functions['listar_mis_notificaciones']['Returns'][number]

export const notificationService = {
  async listar(
    soloNoLeidas = false,
    limite = 30,
    offset = 0,
  ) {
    const { data, error } = await supabase.rpc(
      'listar_mis_notificaciones',
      {
        p_solo_no_leidas: soloNoLeidas,
        p_limite: limite,
        p_offset: offset,
      },
    )
    if (error) throw error
    return data ?? []
  },

  async contar() {
    const { data, error } = await supabase.rpc(
      'contar_notificaciones_no_leidas',
    )
    if (error) throw error
    return data ?? 0
  },

  async marcarLeida(id: string) {
    const { error } = await supabase.rpc(
      'marcar_notificacion_leida',
      { p_notificacion_id: id },
    )
    if (error) throw error
  },

  async marcarTodas() {
    const { data, error } = await supabase.rpc(
      'marcar_todas_notificaciones_leidas',
    )
    if (error) throw error
    return data
  },
}
