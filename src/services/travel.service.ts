import { supabase } from '../lib/supabase'
import type { Database, Json } from '../types/database.types'

type Functions = Database['public']['Functions']

export type EstadoSolicitud =
  Database['public']['Enums']['estado_solicitud']

export type TipoItinerario =
  Database['public']['Enums']['tipo_itinerario']

export type Viaje =
  Functions['listar_mis_viajes']['Returns'][number]

export type Proyecto =
  Functions['listar_proyectos_elegibles']['Returns'][number]

export type Colaborador =
  Functions['listar_colaboradores_elegibles']['Returns'][number]

export interface ItinerarioInput {
  solicitudId: string
  version: number
  viajeros: Json
  servicios: Json
}

export const travelService = {
  async listarViajes(
    busqueda = '',
    estado?: EstadoSolicitud,
    limite = 30,
    offset = 0,
  ) {
    const { data, error } = await supabase.rpc(
      'listar_mis_viajes',
      {
        p_busqueda: busqueda,
        p_estado: estado,
        p_limite: limite,
        p_offset: offset,
      },
    )
    if (error) throw error
    return data ?? []
  },

  async resumen() {
    const { data, error } = await supabase.rpc(
      'resumen_mis_viajes',
    )
    if (error) throw error
    return data
  },

  async proyectos(busqueda = '') {
    const { data, error } = await supabase.rpc(
      'listar_proyectos_elegibles',
      { p_busqueda: busqueda, p_limite: 50 },
    )
    if (error) throw error
    return data ?? []
  },

  async colaboradores(busqueda = '') {
    const { data, error } = await supabase.rpc(
      'listar_colaboradores_elegibles',
      { p_busqueda: busqueda },
    )
    if (error) throw error
    return data ?? []
  },

  async crearBorrador(
    clave: string,
    proyecto?: string,
    tipo?: TipoItinerario,
  ) {
    const { data, error } = await supabase.rpc(
      'crear_borrador',
      {
        p_clave_creacion: clave,
        p_proyecto_id: proyecto,
        p_tipo_itinerario: tipo,
      },
    )
    if (error) throw error
    return data
  },

  async detalle(id: string) {
    const { data, error } = await supabase.rpc(
      'detalle_solicitud',
      { p_solicitud_id: id },
    )
    if (error) throw error
    return data
  },

  async reservas(id: string) {
    const { data, error } = await supabase.rpc(
      'listar_mis_reservas',
      { p_solicitud_id: id },
    )
    if (error) throw error
    return data
  },

  async guardarBorradorCompleto(
    args: Functions['guardar_borrador_con_movilidad']['Args'],
  ) {
    const { data, error } = await supabase.rpc(
      'guardar_borrador_con_movilidad',
      args,
    )

    if (error) throw error
    return data
  },

  async guardarDatos(
    args: Functions['guardar_datos_borrador']['Args'],
  ) {
    const { data, error } = await supabase.rpc(
      'guardar_datos_borrador',
      args,
    )
    if (error) throw error
    return data
  },

  async guardarItinerario(input: ItinerarioInput) {
    const { data, error } = await supabase.rpc(
      'guardar_itinerario',
      {
        p_solicitud_id: input.solicitudId,
        p_version: input.version,
        p_viajeros: input.viajeros,
        p_servicios: input.servicios,
      },
    )
    if (error) throw error
    return data
  },

  async preferencias(id: string, empleados: string[]) {
    const { data, error } = await supabase.rpc(
      'preferencias_viajeros',
      {
        p_solicitud_id: id,
        p_empleados: empleados,
      },
    )
    if (error) throw error
    return data ?? []
  },

  async editarPendiente(
    args: Functions['editar_pendiente_con_movilidad']['Args'],
  ) {
    const { data, error } = await supabase.rpc(
      'editar_pendiente_con_movilidad',
      args,
    )
    if (error) throw error
    return data
  },

  async enviar(id: string, version: number) {
    const { data, error } = await supabase.rpc(
      'enviar_solicitud',
      {
        p_solicitud_id: id,
        p_version: version,
      },
    )
    if (error) throw error
    return data
  },

  async duplicar(id: string, clave: string) {
    const { data, error } = await supabase.rpc(
      'duplicar_solicitud',
      {
        p_solicitud_origen: id,
        p_clave_creacion: clave,
      },
    )
    if (error) throw error
    return data
  },

  async eliminarBorrador(id: string) {
    const { data, error } = await supabase.rpc(
      'eliminar_borrador',
      { p_solicitud_id: id },
    )
    if (error) throw error
    if (!data) throw new Error('No se eliminó el borrador.')
    return data
  },

  async cancelar(
    id: string,
    version: number,
    motivo: string,
  ) {
    const { data, error } = await supabase.rpc(
      'cancelar_mi_solicitud',
      {
        p_solicitud_id: id,
        p_version: version,
        p_motivo: motivo,
      },
    )
    if (error) throw error
    return data
  },
}
