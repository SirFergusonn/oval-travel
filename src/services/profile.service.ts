import { supabase } from '../lib/supabase'
import type { Database } from '../types/database.types'

type Functions = Database['public']['Functions']

export type PreferenciasInput =
  Functions['actualizar_mis_preferencias']['Args']

export const profileService = {
  async obtener() {
    const { data, error } = await supabase.rpc('mi_perfil')
    if (error) throw error
    return data
  },

  async actualizar(input: PreferenciasInput) {
    const { error } = await supabase.rpc(
      'actualizar_mis_preferencias',
      input,
    )
    if (error) throw error
  },

  async documentos() {
    const { data, error } = await supabase.rpc(
      'listar_documentos_viaje',
      { p_incluir_inactivos: false },
    )
    if (error) throw error
    return data ?? []
  },
}
