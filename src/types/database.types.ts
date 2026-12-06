export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "17.1"
  }
  public: {
    Tables: {
      adjuntos: {
        Row: {
          created_at: string
          estado_archivo: string
          id: string
          mime_type: string
          motivo_retiro: string | null
          nombre_archivo: string
          reserva_id: string
          retirado_at: string | null
          retirado_por: string | null
          ruta_storage: string
          subido_por: string
          tamano_bytes: number
          tipo: Database["public"]["Enums"]["tipo_servicio"]
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          estado_archivo?: string
          id?: string
          mime_type?: string
          motivo_retiro?: string | null
          nombre_archivo: string
          reserva_id: string
          retirado_at?: string | null
          retirado_por?: string | null
          ruta_storage: string
          subido_por: string
          tamano_bytes: number
          tipo: Database["public"]["Enums"]["tipo_servicio"]
        }
        Update: {
          created_at?: string
          estado_archivo?: string
          id?: string
          mime_type?: string
          motivo_retiro?: string | null
          nombre_archivo?: string
          reserva_id?: string
          retirado_at?: string | null
          retirado_por?: string | null
          ruta_storage?: string
          subido_por?: string
          tamano_bytes?: number
          tipo?: Database["public"]["Enums"]["tipo_servicio"]
        }
        Relationships: [
          {
            foreignKeyName: "adjuntos_reserva_id_tipo_fkey"
            columns: ["reserva_id", "tipo"]
            isOneToOne: false
            referencedRelation: "reservas"
            referencedColumns: ["id", "tipo"]
          },
          {
            foreignKeyName: "adjuntos_retirado_por_fkey"
            columns: ["retirado_por"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "adjuntos_subido_por_fkey"
            columns: ["subido_por"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      documentos_viaje: {
        Row: {
          activo: boolean
          created_at: string
          empleado_id: string
          fecha_vencimiento: string | null
          id: string
          numero: string
          pais: string
          tipo: string
          tipo_visa: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          activo?: boolean
          created_at?: string
          empleado_id: string
          fecha_vencimiento?: string | null
          id?: string
          numero: string
          pais: string
          tipo: string
          tipo_visa?: string | null
          updated_at?: string
        }
        Update: {
          activo?: boolean
          created_at?: string
          empleado_id?: string
          fecha_vencimiento?: string | null
          id?: string
          numero?: string
          pais?: string
          tipo?: string
          tipo_visa?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "documentos_viaje_empleado_id_fkey"
            columns: ["empleado_id"]
            isOneToOne: false
            referencedRelation: "empleados"
            referencedColumns: ["id"]
          },
        ]
      }
      empleados: {
        Row: {
          activo: boolean
          aerolinea_preferida: string | null
          celular: string | null
          correo: string
          created_at: string
          equipaje_10kg: boolean
          equipaje_15kg: boolean
          equipaje_23kg: boolean
          equipaje_mochila: boolean
          fecha_nacimiento: string | null
          hotel_preferido: string | null
          id: string
          nacionalidad: string | null
          nombre: string
          numero_documento: string | null
          numero_frecuente_1: string | null
          numero_frecuente_2: string | null
          preferencia_asiento: string | null
          preferencias_adicionales: string | null
          programa_frecuente_1: string | null
          programa_frecuente_2: string | null
          tipo_documento: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          activo?: boolean
          aerolinea_preferida?: string | null
          celular?: string | null
          correo: string
          created_at?: string
          equipaje_10kg?: boolean
          equipaje_15kg?: boolean
          equipaje_23kg?: boolean
          equipaje_mochila?: boolean
          fecha_nacimiento?: string | null
          hotel_preferido?: string | null
          id?: string
          nacionalidad?: string | null
          nombre: string
          numero_documento?: string | null
          numero_frecuente_1?: string | null
          numero_frecuente_2?: string | null
          preferencia_asiento?: string | null
          preferencias_adicionales?: string | null
          programa_frecuente_1?: string | null
          programa_frecuente_2?: string | null
          tipo_documento?: string | null
          updated_at?: string
        }
        Update: {
          activo?: boolean
          aerolinea_preferida?: string | null
          celular?: string | null
          correo?: string
          created_at?: string
          equipaje_10kg?: boolean
          equipaje_15kg?: boolean
          equipaje_23kg?: boolean
          equipaje_mochila?: boolean
          fecha_nacimiento?: string | null
          hotel_preferido?: string | null
          id?: string
          nacionalidad?: string | null
          nombre?: string
          numero_documento?: string | null
          numero_frecuente_1?: string | null
          numero_frecuente_2?: string | null
          preferencia_asiento?: string | null
          preferencias_adicionales?: string | null
          programa_frecuente_1?: string | null
          programa_frecuente_2?: string | null
          tipo_documento?: string | null
          updated_at?: string
        }
        Relationships: []
      }
      historial_administrativo: {
        Row: {
          accion: string
          actor_id: string
          created_at: string
          datos_anteriores: Json | null
          datos_nuevos: Json | null
          empleado_id: string
          id: string
          motivo: string
        }
        ComputedFields: never
        Insert: {
          accion: string
          actor_id: string
          created_at?: string
          datos_anteriores?: Json | null
          datos_nuevos?: Json | null
          empleado_id: string
          id?: string
          motivo: string
        }
        Update: {
          accion?: string
          actor_id?: string
          created_at?: string
          datos_anteriores?: Json | null
          datos_nuevos?: Json | null
          empleado_id?: string
          id?: string
          motivo?: string
        }
        Relationships: [
          {
            foreignKeyName: "historial_administrativo_actor_id_fkey"
            columns: ["actor_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "historial_administrativo_empleado_id_fkey"
            columns: ["empleado_id"]
            isOneToOne: false
            referencedRelation: "empleados"
            referencedColumns: ["id"]
          },
        ]
      }
      historial_importaciones: {
        Row: {
          aplicada_at: string | null
          clave_importacion: string | null
          created_at: string
          desactivacion_confirmada: boolean
          errores: NonNullable<Json>
          estado: Database["public"]["Enums"]["estado_importacion"]
          hash_archivo: string | null
          id: string
          importado_por: string
          nombre_archivo: string
          registros_actualizados: number
          registros_con_error: number
          registros_desactivados: number
          registros_nuevos: number
          registros_por_desactivar: number
          registros_reactivados: number
          registros_sin_cambios: number
          registros_validos: number
          resumen: NonNullable<Json>
          tipo: Database["public"]["Enums"]["tipo_importacion"]
          total_registros: number
        }
        ComputedFields: never
        Insert: {
          aplicada_at?: string | null
          clave_importacion?: string | null
          created_at?: string
          desactivacion_confirmada?: boolean
          errores?: NonNullable<Json>
          estado?: Database["public"]["Enums"]["estado_importacion"]
          hash_archivo?: string | null
          id?: string
          importado_por: string
          nombre_archivo: string
          registros_actualizados?: number
          registros_con_error?: number
          registros_desactivados?: number
          registros_nuevos?: number
          registros_por_desactivar?: number
          registros_reactivados?: number
          registros_sin_cambios?: number
          registros_validos?: number
          resumen?: NonNullable<Json>
          tipo: Database["public"]["Enums"]["tipo_importacion"]
          total_registros?: number
        }
        Update: {
          aplicada_at?: string | null
          clave_importacion?: string | null
          created_at?: string
          desactivacion_confirmada?: boolean
          errores?: NonNullable<Json>
          estado?: Database["public"]["Enums"]["estado_importacion"]
          hash_archivo?: string | null
          id?: string
          importado_por?: string
          nombre_archivo?: string
          registros_actualizados?: number
          registros_con_error?: number
          registros_desactivados?: number
          registros_nuevos?: number
          registros_por_desactivar?: number
          registros_reactivados?: number
          registros_sin_cambios?: number
          registros_validos?: number
          resumen?: NonNullable<Json>
          tipo?: Database["public"]["Enums"]["tipo_importacion"]
          total_registros?: number
        }
        Relationships: [
          {
            foreignKeyName: "historial_importaciones_importado_por_fkey"
            columns: ["importado_por"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      historial_solicitudes: {
        Row: {
          actor_id: string | null
          created_at: string
          datos_anteriores: Json | null
          datos_nuevos: Json | null
          descripcion: string
          estado_anterior:
            | Database["public"]["Enums"]["estado_solicitud"]
            | null
          estado_nuevo: Database["public"]["Enums"]["estado_solicitud"] | null
          evento: Database["public"]["Enums"]["tipo_evento_solicitud"]
          id: string
          solicitud_id: string
          solo_administrativo: boolean
        }
        ComputedFields: never
        Insert: {
          actor_id?: string | null
          created_at?: string
          datos_anteriores?: Json | null
          datos_nuevos?: Json | null
          descripcion: string
          estado_anterior?:
            | Database["public"]["Enums"]["estado_solicitud"]
            | null
          estado_nuevo?: Database["public"]["Enums"]["estado_solicitud"] | null
          evento: Database["public"]["Enums"]["tipo_evento_solicitud"]
          id?: string
          solicitud_id: string
          solo_administrativo?: boolean
        }
        Update: {
          actor_id?: string | null
          created_at?: string
          datos_anteriores?: Json | null
          datos_nuevos?: Json | null
          descripcion?: string
          estado_anterior?:
            | Database["public"]["Enums"]["estado_solicitud"]
            | null
          estado_nuevo?: Database["public"]["Enums"]["estado_solicitud"] | null
          evento?: Database["public"]["Enums"]["tipo_evento_solicitud"]
          id?: string
          solicitud_id?: string
          solo_administrativo?: boolean
        }
        Relationships: [
          {
            foreignKeyName: "historial_solicitudes_actor_id_fkey"
            columns: ["actor_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "historial_solicitudes_solicitud_id_fkey"
            columns: ["solicitud_id"]
            isOneToOne: false
            referencedRelation: "solicitudes"
            referencedColumns: ["id"]
          },
        ]
      }
      movimientos_costos: {
        Row: {
          clave_movimiento: string | null
          concepto: string | null
          created_at: string
          fecha_movimiento: string
          id: string
          movimiento_origen_id: string | null
          referencia_pago: string | null
          registrado_por: string
          reserva_id: string
          tipo_movimiento: Database["public"]["Enums"]["tipo_movimiento_costo"]
          tipo_servicio: Database["public"]["Enums"]["tipo_servicio"]
          valor_cop: number
        }
        ComputedFields: never
        Insert: {
          clave_movimiento?: string | null
          concepto?: string | null
          created_at?: string
          fecha_movimiento?: string
          id?: string
          movimiento_origen_id?: string | null
          referencia_pago?: string | null
          registrado_por: string
          reserva_id: string
          tipo_movimiento: Database["public"]["Enums"]["tipo_movimiento_costo"]
          tipo_servicio: Database["public"]["Enums"]["tipo_servicio"]
          valor_cop: number
        }
        Update: {
          clave_movimiento?: string | null
          concepto?: string | null
          created_at?: string
          fecha_movimiento?: string
          id?: string
          movimiento_origen_id?: string | null
          referencia_pago?: string | null
          registrado_por?: string
          reserva_id?: string
          tipo_movimiento?: Database["public"]["Enums"]["tipo_movimiento_costo"]
          tipo_servicio?: Database["public"]["Enums"]["tipo_servicio"]
          valor_cop?: number
        }
        Relationships: [
          {
            foreignKeyName: "movimientos_costos_registrado_por_fkey"
            columns: ["registrado_por"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "movimientos_costos_reserva_id_movimiento_origen_id_fkey"
            columns: ["reserva_id", "movimiento_origen_id"]
            isOneToOne: false
            referencedRelation: "movimientos_costos"
            referencedColumns: ["reserva_id", "id"]
          },
          {
            foreignKeyName: "movimientos_costos_reserva_id_tipo_servicio_fkey"
            columns: ["reserva_id", "tipo_servicio"]
            isOneToOne: false
            referencedRelation: "reservas"
            referencedColumns: ["id", "tipo"]
          },
        ]
      }
      notificaciones: {
        Row: {
          clave_evento: string
          created_at: string
          destinatario_id: string
          documento_id: string | null
          id: string
          leida_at: string | null
          mensaje: string
          solicitud_id: string | null
          tipo: Database["public"]["Enums"]["tipo_notificacion"]
          titulo: string
        }
        ComputedFields: never
        Insert: {
          clave_evento: string
          created_at?: string
          destinatario_id: string
          documento_id?: string | null
          id?: string
          leida_at?: string | null
          mensaje: string
          solicitud_id?: string | null
          tipo: Database["public"]["Enums"]["tipo_notificacion"]
          titulo: string
        }
        Update: {
          clave_evento?: string
          created_at?: string
          destinatario_id?: string
          documento_id?: string | null
          id?: string
          leida_at?: string | null
          mensaje?: string
          solicitud_id?: string | null
          tipo?: Database["public"]["Enums"]["tipo_notificacion"]
          titulo?: string
        }
        Relationships: [
          {
            foreignKeyName: "notificaciones_destinatario_id_fkey"
            columns: ["destinatario_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "notificaciones_documento_id_fkey"
            columns: ["documento_id"]
            isOneToOne: false
            referencedRelation: "documentos_viaje"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "notificaciones_solicitud_id_fkey"
            columns: ["solicitud_id"]
            isOneToOne: false
            referencedRelation: "solicitudes"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          activo: boolean
          created_at: string
          empleado_id: string
          id: string
          rol: Database["public"]["Enums"]["rol_usuario"]
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          activo?: boolean
          created_at?: string
          empleado_id: string
          id: string
          rol?: Database["public"]["Enums"]["rol_usuario"]
          updated_at?: string
        }
        Update: {
          activo?: boolean
          created_at?: string
          empleado_id?: string
          id?: string
          rol?: Database["public"]["Enums"]["rol_usuario"]
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "profiles_empleado_id_fkey"
            columns: ["empleado_id"]
            isOneToOne: true
            referencedRelation: "empleados"
            referencedColumns: ["id"]
          },
        ]
      }
      proyectos: {
        Row: {
          activo: boolean
          codigo: string
          created_at: string
          id: string
          nombre: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          activo?: boolean
          codigo: string
          created_at?: string
          id?: string
          nombre: string
          updated_at?: string
        }
        Update: {
          activo?: boolean
          codigo?: string
          created_at?: string
          id?: string
          nombre?: string
          updated_at?: string
        }
        Relationships: []
      }
      reserva_servicio_viajeros: {
        Row: {
          asiento_asignado: string | null
          created_at: string
          id: string
          reserva_id: string
          servicio_id: string
          solicitud_id: string
          solicitud_viajero_id: string
        }
        ComputedFields: never
        Insert: {
          asiento_asignado?: string | null
          created_at?: string
          id?: string
          reserva_id: string
          servicio_id: string
          solicitud_id: string
          solicitud_viajero_id: string
        }
        Update: {
          asiento_asignado?: string | null
          created_at?: string
          id?: string
          reserva_id?: string
          servicio_id?: string
          solicitud_id?: string
          solicitud_viajero_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "reserva_servicio_viajeros_solicitud_id_reserva_id_servicio_fkey"
            columns: ["solicitud_id", "reserva_id", "servicio_id"]
            isOneToOne: false
            referencedRelation: "reserva_servicios"
            referencedColumns: ["solicitud_id", "reserva_id", "servicio_id"]
          },
          {
            foreignKeyName: "reserva_servicio_viajeros_solicitud_id_servicio_id_solicit_fkey"
            columns: ["solicitud_id", "servicio_id", "solicitud_viajero_id"]
            isOneToOne: false
            referencedRelation: "servicio_viajeros"
            referencedColumns: [
              "solicitud_id",
              "servicio_id",
              "solicitud_viajero_id",
            ]
          },
        ]
      }
      reserva_servicios: {
        Row: {
          created_at: string
          id: string
          reserva_id: string
          servicio_id: string
          solicitud_id: string
          tipo: Database["public"]["Enums"]["tipo_servicio"]
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          reserva_id: string
          servicio_id: string
          solicitud_id: string
          tipo: Database["public"]["Enums"]["tipo_servicio"]
        }
        Update: {
          created_at?: string
          id?: string
          reserva_id?: string
          servicio_id?: string
          solicitud_id?: string
          tipo?: Database["public"]["Enums"]["tipo_servicio"]
        }
        Relationships: [
          {
            foreignKeyName: "reserva_servicios_solicitud_id_reserva_id_tipo_fkey"
            columns: ["solicitud_id", "reserva_id", "tipo"]
            isOneToOne: false
            referencedRelation: "reservas"
            referencedColumns: ["solicitud_id", "id", "tipo"]
          },
          {
            foreignKeyName: "reserva_servicios_solicitud_id_servicio_id_tipo_fkey"
            columns: ["solicitud_id", "servicio_id", "tipo"]
            isOneToOne: false
            referencedRelation: "servicios"
            referencedColumns: ["solicitud_id", "id", "tipo"]
          },
        ]
      }
      reservas: {
        Row: {
          cancelada: boolean
          cancelada_at: string | null
          clave_registro: string | null
          created_at: string
          fecha_reserva: string | null
          id: string
          instrucciones: string | null
          localizador: string | null
          motivo_cancelacion: string | null
          observaciones_administrativas: string | null
          proveedor: string | null
          registrada_por: string
          solicitud_id: string
          tarifa_corporativa: boolean | null
          tipo: Database["public"]["Enums"]["tipo_servicio"]
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          cancelada?: boolean
          cancelada_at?: string | null
          clave_registro?: string | null
          created_at?: string
          fecha_reserva?: string | null
          id?: string
          instrucciones?: string | null
          localizador?: string | null
          motivo_cancelacion?: string | null
          observaciones_administrativas?: string | null
          proveedor?: string | null
          registrada_por: string
          solicitud_id: string
          tarifa_corporativa?: boolean | null
          tipo: Database["public"]["Enums"]["tipo_servicio"]
          updated_at?: string
        }
        Update: {
          cancelada?: boolean
          cancelada_at?: string | null
          clave_registro?: string | null
          created_at?: string
          fecha_reserva?: string | null
          id?: string
          instrucciones?: string | null
          localizador?: string | null
          motivo_cancelacion?: string | null
          observaciones_administrativas?: string | null
          proveedor?: string | null
          registrada_por?: string
          solicitud_id?: string
          tarifa_corporativa?: boolean | null
          tipo?: Database["public"]["Enums"]["tipo_servicio"]
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "reservas_registrada_por_fkey"
            columns: ["registrada_por"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "reservas_solicitud_id_fkey"
            columns: ["solicitud_id"]
            isOneToOne: false
            referencedRelation: "solicitudes"
            referencedColumns: ["id"]
          },
        ]
      }
      servicio_viajeros: {
        Row: {
          asiento_asignado: string | null
          created_at: string
          equipaje_10kg: boolean
          equipaje_15kg: boolean
          equipaje_23kg: boolean
          equipaje_mochila: boolean
          id: string
          observaciones: string | null
          preferencia_asiento: string | null
          servicio_id: string
          solicitud_id: string
          solicitud_viajero_id: string
        }
        ComputedFields: never
        Insert: {
          asiento_asignado?: string | null
          created_at?: string
          equipaje_10kg?: boolean
          equipaje_15kg?: boolean
          equipaje_23kg?: boolean
          equipaje_mochila?: boolean
          id?: string
          observaciones?: string | null
          preferencia_asiento?: string | null
          servicio_id: string
          solicitud_id: string
          solicitud_viajero_id: string
        }
        Update: {
          asiento_asignado?: string | null
          created_at?: string
          equipaje_10kg?: boolean
          equipaje_15kg?: boolean
          equipaje_23kg?: boolean
          equipaje_mochila?: boolean
          id?: string
          observaciones?: string | null
          preferencia_asiento?: string | null
          servicio_id?: string
          solicitud_id?: string
          solicitud_viajero_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "servicio_viajeros_solicitud_id_servicio_id_fkey"
            columns: ["solicitud_id", "servicio_id"]
            isOneToOne: false
            referencedRelation: "servicios"
            referencedColumns: ["solicitud_id", "id"]
          },
          {
            foreignKeyName: "servicio_viajeros_solicitud_id_solicitud_viajero_id_fkey"
            columns: ["solicitud_id", "solicitud_viajero_id"]
            isOneToOne: false
            referencedRelation: "solicitud_viajeros"
            referencedColumns: ["solicitud_id", "id"]
          },
        ]
      }
      servicios: {
        Row: {
          aerolinea: string | null
          aeropuerto_destino: string | null
          aeropuerto_origen: string | null
          cancelado: boolean
          cancelado_at: string | null
          cantidad_habitaciones: number | null
          ciudad_destino: string | null
          ciudad_origen: string | null
          created_at: string
          direccion_destino: string | null
          direccion_hotel: string | null
          direccion_recogida: string | null
          fecha_fin: string | null
          fecha_inicio: string | null
          franja_horaria_preferida: string | null
          hora_fin: string | null
          hora_inicio: string | null
          id: string
          motivo_cancelacion: string | null
          nombre_hotel: string | null
          numero_vuelo: string | null
          observaciones: string | null
          orden: number
          pais_destino: string | null
          pais_origen: string | null
          preferencia_hotel: string | null
          sentido_traslado: string | null
          servicios_hotel: string | null
          solicitud_id: string
          tipo: Database["public"]["Enums"]["tipo_servicio"]
          tipo_habitacion: string | null
          tipo_transporte: string | null
          updated_at: string
          zona_horaria_fin: string | null
          zona_horaria_inicio: string | null
        }
        ComputedFields: never
        Insert: {
          aerolinea?: string | null
          aeropuerto_destino?: string | null
          aeropuerto_origen?: string | null
          cancelado?: boolean
          cancelado_at?: string | null
          cantidad_habitaciones?: number | null
          ciudad_destino?: string | null
          ciudad_origen?: string | null
          created_at?: string
          direccion_destino?: string | null
          direccion_hotel?: string | null
          direccion_recogida?: string | null
          fecha_fin?: string | null
          fecha_inicio?: string | null
          franja_horaria_preferida?: string | null
          hora_fin?: string | null
          hora_inicio?: string | null
          id?: string
          motivo_cancelacion?: string | null
          nombre_hotel?: string | null
          numero_vuelo?: string | null
          observaciones?: string | null
          orden?: number
          pais_destino?: string | null
          pais_origen?: string | null
          preferencia_hotel?: string | null
          sentido_traslado?: string | null
          servicios_hotel?: string | null
          solicitud_id: string
          tipo: Database["public"]["Enums"]["tipo_servicio"]
          tipo_habitacion?: string | null
          tipo_transporte?: string | null
          updated_at?: string
          zona_horaria_fin?: string | null
          zona_horaria_inicio?: string | null
        }
        Update: {
          aerolinea?: string | null
          aeropuerto_destino?: string | null
          aeropuerto_origen?: string | null
          cancelado?: boolean
          cancelado_at?: string | null
          cantidad_habitaciones?: number | null
          ciudad_destino?: string | null
          ciudad_origen?: string | null
          created_at?: string
          direccion_destino?: string | null
          direccion_hotel?: string | null
          direccion_recogida?: string | null
          fecha_fin?: string | null
          fecha_inicio?: string | null
          franja_horaria_preferida?: string | null
          hora_fin?: string | null
          hora_inicio?: string | null
          id?: string
          motivo_cancelacion?: string | null
          nombre_hotel?: string | null
          numero_vuelo?: string | null
          observaciones?: string | null
          orden?: number
          pais_destino?: string | null
          pais_origen?: string | null
          preferencia_hotel?: string | null
          sentido_traslado?: string | null
          servicios_hotel?: string | null
          solicitud_id?: string
          tipo?: Database["public"]["Enums"]["tipo_servicio"]
          tipo_habitacion?: string | null
          tipo_transporte?: string | null
          updated_at?: string
          zona_horaria_fin?: string | null
          zona_horaria_inicio?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "servicios_solicitud_id_fkey"
            columns: ["solicitud_id"]
            isOneToOne: false
            referencedRelation: "solicitudes"
            referencedColumns: ["id"]
          },
        ]
      }
      solicitud_viajeros: {
        Row: {
          created_at: string
          empleado_id: string
          id: string
          observaciones: string | null
          solicitud_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          empleado_id: string
          id?: string
          observaciones?: string | null
          solicitud_id: string
        }
        Update: {
          created_at?: string
          empleado_id?: string
          id?: string
          observaciones?: string | null
          solicitud_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "solicitud_viajeros_empleado_id_fkey"
            columns: ["empleado_id"]
            isOneToOne: false
            referencedRelation: "empleados"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "solicitud_viajeros_solicitud_id_fkey"
            columns: ["solicitud_id"]
            isOneToOne: false
            referencedRelation: "solicitudes"
            referencedColumns: ["id"]
          },
        ]
      }
      solicitudes: {
        Row: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        ComputedFields: never
        Insert: {
          cancelada_at?: string | null
          clave_creacion?: string | null
          comentarios?: string | null
          confirmada_at?: string | null
          consecutivo?: never
          created_at?: string
          duplicada_de?: string | null
          enviada_at?: string | null
          estado?: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at?: string | null
          gestor_id?: string | null
          id?: string
          motivo_cancelacion?: string | null
          proyecto_id?: string | null
          solicitante_id: string
          tipo_itinerario?:
            | Database["public"]["Enums"]["tipo_itinerario"]
            | null
          updated_at?: string
          version?: number
        }
        Update: {
          cancelada_at?: string | null
          clave_creacion?: string | null
          comentarios?: string | null
          confirmada_at?: string | null
          consecutivo?: never
          created_at?: string
          duplicada_de?: string | null
          enviada_at?: string | null
          estado?: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at?: string | null
          gestor_id?: string | null
          id?: string
          motivo_cancelacion?: string | null
          proyecto_id?: string | null
          solicitante_id?: string
          tipo_itinerario?:
            | Database["public"]["Enums"]["tipo_itinerario"]
            | null
          updated_at?: string
          version?: number
        }
        Relationships: [
          {
            foreignKeyName: "solicitudes_duplicada_de_fkey"
            columns: ["duplicada_de"]
            isOneToOne: false
            referencedRelation: "solicitudes"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "solicitudes_gestor_id_fkey"
            columns: ["gestor_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "solicitudes_proyecto_id_fkey"
            columns: ["proyecto_id"]
            isOneToOne: false
            referencedRelation: "proyectos"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "solicitudes_solicitante_id_fkey"
            columns: ["solicitante_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      actualizar_estado_cuenta: {
        Args: { p_activo: boolean; p_motivo: string; p_usuario_id: string }
        Returns: undefined
      }
      actualizar_mis_preferencias: {
        Args: {
          p_aerolinea: string
          p_asiento: string
          p_celular: string
          p_equipaje_10kg: boolean
          p_equipaje_15kg: boolean
          p_equipaje_23kg: boolean
          p_hotel: string
          p_mochila: boolean
          p_numero_1: string
          p_numero_2: string
          p_preferencias: string
          p_programa_1: string
          p_programa_2: string
        }
        Returns: undefined
      }
      actualizar_servicio_definitivo: {
        Args: {
          p_datos: Json
          p_motivo: string
          p_servicio_id: string
          p_solicitud_id: string
          p_version: number
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      aplicar_importacion_colaboradores: {
        Args: {
          p_clave_importacion: string
          p_desactivar_ausentes?: boolean
          p_huella_validacion: string
          p_nombre_archivo: string
          p_registros: Json
        }
        Returns: Json
      }
      aplicar_importacion_proyectos: {
        Args: {
          p_clave_importacion: string
          p_desactivar_ausentes?: boolean
          p_huella_validacion: string
          p_nombre_archivo: string
          p_registros: Json
        }
        Returns: Json
      }
      asignar_solicitud: {
        Args: { p_gestor_id: string; p_solicitud_id: string; p_version: number }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      bandeja_administrativa: {
        Args: {
          p_busqueda?: string
          p_estado?: Database["public"]["Enums"]["estado_solicitud"]
          p_gestor_id?: string
          p_limite?: number
          p_offset?: number
          p_proyecto_id?: string
          p_sin_asignar?: boolean
        }
        Returns: {
          cantidad_servicios: number
          cantidad_viajeros: number
          ciudad_destino: string
          ciudad_origen: string
          codigo_proyecto: string
          consecutivo: number
          enviada_at: string
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestor_id: string
          nombre_gestor: string
          nombre_proyecto: string
          primera_salida: string
          prioridad: string
          proyecto_id: string
          solicitante: string
          solicitud_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"]
          total_resultados: number
          ultima_fecha: string
          version: number
        }[]
      }
      calendario_administrativo: {
        Args: {
          p_desde: string
          p_empleado_id?: string
          p_estado?: Database["public"]["Enums"]["estado_solicitud"]
          p_hasta: string
          p_proyecto_id?: string
          p_tipo?: Database["public"]["Enums"]["tipo_servicio"]
        }
        Returns: {
          codigo_proyecto: string
          consecutivo: number
          estado: Database["public"]["Enums"]["estado_solicitud"]
          fecha_fin: string
          fecha_inicio: string
          gestionado: boolean
          hora_fin: string
          hora_inicio: string
          nombre_proyecto: string
          servicio_id: string
          solicitud_id: string
          tipo: Database["public"]["Enums"]["tipo_servicio"]
          titulo: string
          viajeros: Json
          zona_horaria_fin: string
          zona_horaria_inicio: string
        }[]
      }
      cambiar_rol_usuario: {
        Args: {
          p_motivo: string
          p_nuevo_rol: Database["public"]["Enums"]["rol_usuario"]
          p_usuario_id: string
        }
        Returns: undefined
      }
      cancelar_mi_solicitud: {
        Args: { p_motivo: string; p_solicitud_id: string; p_version: number }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      cancelar_reserva: {
        Args: {
          p_motivo: string
          p_reserva_id: string
          p_solicitud_id: string
          p_version: number
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      cancelar_servicio: {
        Args: {
          p_motivo: string
          p_servicio_id: string
          p_solicitud_id: string
          p_version: number
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      cancelar_solicitud_administrativa: {
        Args: { p_motivo: string; p_solicitud_id: string; p_version: number }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      confirmar_adjunto_reserva: {
        Args: { p_adjunto_id: string }
        Returns: Json
      }
      contar_notificaciones_no_leidas: {
        Args: Record<PropertyKey, never>
        Returns: number
      }
      crear_borrador: {
        Args: {
          p_clave_creacion: string
          p_proyecto_id?: string
          p_tipo_itinerario?: Database["public"]["Enums"]["tipo_itinerario"]
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      desactivar_documento_viaje: {
        Args: { p_documento_id: string; p_motivo: string }
        Returns: undefined
      }
      detalle_costos: {
        Args: {
          p_criterio?: string
          p_desde: string
          p_hasta: string
          p_limite?: number
          p_offset?: number
          p_proyecto_id?: string
          p_tipo?: Database["public"]["Enums"]["tipo_servicio"]
        }
        Returns: {
          codigo_proyecto: string
          concepto: string
          consecutivo: number
          estado_solicitud: Database["public"]["Enums"]["estado_solicitud"]
          fecha_movimiento: string
          movimiento_id: string
          nombre_proyecto: string
          primera_fecha_viaje: string
          proveedor: string
          proyecto_id: string
          reserva_cancelada: boolean
          reserva_id: string
          solicitud_id: string
          tipo_movimiento: Database["public"]["Enums"]["tipo_movimiento_costo"]
          tipo_servicio: Database["public"]["Enums"]["tipo_servicio"]
          total_resultados: number
          ultima_fecha_viaje: string
          valor_cop: number
        }[]
      }
      detalle_solicitud: { Args: { p_solicitud_id: string }; Returns: Json }
      duplicar_solicitud: {
        Args: { p_clave_creacion: string; p_solicitud_origen: string }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      editar_solicitud_pendiente: {
        Args: {
          p_comentarios: string
          p_proyecto_id: string
          p_servicios: Json
          p_solicitud_id: string
          p_tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"]
          p_version: number
          p_viajeros: Json
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      editar_pendiente_con_movilidad: {
        Args: {
          p_modalidad_movilidad: string | null
          p_comentarios: string
          p_proyecto_id: string
          p_servicios: Json
          p_solicitud_id: string
          p_tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"]
          p_version: number
          p_viajeros: Json
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      enviar_solicitud: {
        Args: { p_solicitud_id: string; p_version: number }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      evolucion_mensual_costos: {
        Args: {
          p_desde: string
          p_hasta: string
          p_proyecto_id?: string
          p_tipo?: Database["public"]["Enums"]["tipo_servicio"]
        }
        Returns: {
          ajustes_cop: number
          compras_cop: number
          costo_neto_cop: number
          devoluciones_cop: number
          mes: string
          penalidades_cop: number
        }[]
      }
      guardar_borrador_completo: {
        Args: {
          p_comentarios: string
          p_proyecto_id: string
          p_servicios: Json
          p_solicitud_id: string
          p_tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"]
          p_version: number
          p_viajeros: Json
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      guardar_borrador_con_movilidad: {
        Args: {
          p_modalidad_movilidad: string | null
          p_comentarios: string
          p_proyecto_id: string
          p_servicios: Json
          p_solicitud_id: string
          p_tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"]
          p_version: number
          p_viajeros: Json
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      guardar_datos_borrador: {
        Args: {
          p_comentarios: string
          p_proyecto_id: string
          p_solicitud_id: string
          p_tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"]
          p_version: number
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      guardar_documento_viaje: {
        Args: {
          p_documento_id: string
          p_empleado_id: string
          p_fecha_vencimiento: string
          p_motivo: string
          p_numero: string
          p_pais: string
          p_tipo: string
          p_tipo_visa: string
        }
        Returns: string
      }
      guardar_itinerario: {
        Args: {
          p_servicios: Json
          p_solicitud_id: string
          p_version: number
          p_viajeros: Json
        }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      listar_adjuntos_reserva: {
        Args: { p_reserva_id: string }
        Returns: {
          adjunto_id: string
          created_at: string
          mime_type: string
          nombre_archivo: string
          ruta_storage: string
          subido_por: string
          tamano_bytes: number
        }[]
      }
      listar_alertas_documentales: {
        Args: {
          p_busqueda?: string
          p_estado?: string
          p_limite?: number
          p_offset?: number
        }
        Returns: {
          dias_restantes: number
          documento_id: string
          empleado_id: string
          estado: string
          fecha_vencimiento: string
          nombre: string
          pais: string
          tipo: string
          total_resultados: number
        }[]
      }
      listar_colaboradores_admin: {
        Args: {
          p_busqueda?: string
          p_estado?: string
          p_limite?: number
          p_offset?: number
        }
        Returns: {
          activo: boolean
          correo: string
          empleado_id: string
          estado_cuenta: string
          nombre: string
          rol: Database["public"]["Enums"]["rol_usuario"]
          total_resultados: number
          usuario_id: string
        }[]
      }
      listar_colaboradores_elegibles: {
        Args: { p_busqueda?: string }
        Returns: {
          id: string
          nombre: string
        }[]
      }
      listar_documentos_viaje: {
        Args: { p_empleado_id?: string; p_incluir_inactivos?: boolean }
        Returns: {
          activo: boolean
          dias_restantes: number
          documento_id: string
          empleado_id: string
          estado: string
          fecha_vencimiento: string
          numero: string
          pais: string
          tipo: string
          tipo_visa: string
        }[]
      }
      listar_gestores: {
        Args: Record<PropertyKey, never>
        Returns: {
          nombre: string
          rol: Database["public"]["Enums"]["rol_usuario"]
          usuario_id: string
        }[]
      }
      listar_importaciones: {
        Args: {
          p_limite?: number
          p_offset?: number
          p_tipo?: Database["public"]["Enums"]["tipo_importacion"]
        }
        Returns: {
          created_at: string
          estado: Database["public"]["Enums"]["estado_importacion"]
          importacion_id: string
          nombre_archivo: string
          registros_actualizados: number
          registros_con_error: number
          registros_desactivados: number
          registros_nuevos: number
          registros_reactivados: number
          registros_sin_cambios: number
          responsable: string
          tipo: Database["public"]["Enums"]["tipo_importacion"]
          total_registros: number
        }[]
      }
      listar_mis_notificaciones: {
        Args: {
          p_limite?: number
          p_offset?: number
          p_solo_no_leidas?: boolean
          p_tipo?: Database["public"]["Enums"]["tipo_notificacion"]
        }
        Returns: {
          created_at: string
          documento_id: string
          leida_at: string
          mensaje: string
          notificacion_id: string
          solicitud_id: string
          tipo: Database["public"]["Enums"]["tipo_notificacion"]
          titulo: string
          total_resultados: number
        }[]
      }
      listar_mis_reservas: { Args: { p_solicitud_id: string }; Returns: Json }
      listar_mis_viajes: {
        Args: {
          p_busqueda?: string
          p_estado?: Database["public"]["Enums"]["estado_solicitud"]
          p_limite?: number
          p_offset?: number
        }
        Returns: {
          cantidad_viajeros: number
          ciudad_destino: string
          ciudad_origen: string
          codigo_proyecto: string
          consecutivo: number
          estado: Database["public"]["Enums"]["estado_solicitud"]
          nombre_proyecto: string
          primera_fecha: string
          solicitud_id: string
          soy_solicitante: boolean
          soy_viajero: boolean
          tiene_hotel: boolean
          tiene_traslado: boolean
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"]
          total_resultados: number
          ultima_fecha: string
          updated_at: string
          version: number
        }[]
      }
      listar_proyectos_elegibles: {
        Args: { p_busqueda?: string; p_limite?: number }
        Returns: {
          codigo: string
          nombre: string
          proyecto_id: string
        }[]
      }
      marcar_notificacion_leida: {
        Args: { p_notificacion_id: string }
        Returns: undefined
      }
      marcar_todas_notificaciones_leidas: {
        Args: Record<PropertyKey, never>
        Returns: number
      }
      mi_perfil: { Args: Record<PropertyKey, never>; Returns: Json }
      mi_sesion: {
        Args: Record<PropertyKey, never>
        Returns: {
          correo: string
          empleado_id: string
          nombre: string
          rol: Database["public"]["Enums"]["rol_usuario"]
          usuario_id: string
        }[]
      }
      preferencias_viajeros: {
        Args: { p_empleados: string[]; p_solicitud_id: string }
        Returns: {
          aerolinea_preferida: string
          empleado_id: string
          equipaje_10kg: boolean
          equipaje_15kg: boolean
          equipaje_23kg: boolean
          equipaje_mochila: boolean
          hotel_preferido: string
          nombre: string
          preferencia_asiento: string
        }[]
      }
      preparar_adjunto_reserva: {
        Args: {
          p_nombre_archivo: string
          p_reserva_id: string
          p_tamano_bytes: number
        }
        Returns: Json
      }
      previsualizar_importacion_colaboradores: {
        Args: { p_registros: Json }
        Returns: Json
      }
      previsualizar_importacion_proyectos: {
        Args: { p_registros: Json }
        Returns: Json
      }
      progreso_solicitud: {
        Args: { p_solicitud_id: string }
        Returns: {
          porcentaje: number
          servicios_gestionados: number
          servicios_pendientes: number
          total_servicios: number
        }[]
      }
      registrar_movimiento_financiero: {
        Args: {
          p_clave_movimiento: string
          p_concepto: string
          p_fecha: string
          p_movimiento_origen_id?: string
          p_referencia_pago?: string
          p_reserva_id: string
          p_tipo: Database["public"]["Enums"]["tipo_movimiento_costo"]
          p_valor_cop: number
          p_version: number
        }
        Returns: Json
      }
      registrar_reserva: {
        Args: {
          p_asignaciones: Json
          p_clave_registro: string
          p_fecha_reserva: string
          p_instrucciones: string
          p_localizador: string
          p_observaciones_administrativas: string
          p_proveedor: string
          p_solicitud_id: string
          p_tarifa_corporativa: boolean
          p_tipo: Database["public"]["Enums"]["tipo_servicio"]
          p_valor_cop: number
          p_version: number
        }
        Returns: Json
      }
      resumen_colaboradores: { Args: Record<PropertyKey, never>; Returns: Json }
      resumen_costos_proyectos: {
        Args: {
          p_criterio?: string
          p_desde: string
          p_hasta: string
          p_proyecto_id?: string
          p_tipo?: Database["public"]["Enums"]["tipo_servicio"]
        }
        Returns: {
          ajustes_cop: number
          cantidad_movimientos: number
          cantidad_reservas: number
          cantidad_solicitudes: number
          codigo_proyecto: string
          compras_cop: number
          costo_neto_cop: number
          costo_neto_hoteles_cop: number
          costo_neto_vuelos_cop: number
          devoluciones_cop: number
          nombre_proyecto: string
          penalidades_cop: number
          proyecto_id: string
        }[]
      }
      resumen_mis_viajes: { Args: Record<PropertyKey, never>; Returns: Json }
      resumen_operativo_admin: {
        Args: Record<PropertyKey, never>
        Returns: Json
      }
      retirar_adjunto_reserva: {
        Args: { p_adjunto_id: string; p_motivo: string }
        Returns: undefined
      }
      tomar_solicitud: {
        Args: { p_solicitud_id: string; p_version: number }
        Returns: {
          cancelada_at: string | null
          clave_creacion: string | null
          comentarios: string | null
          confirmada_at: string | null
          consecutivo: number
          created_at: string
          duplicada_de: string | null
          enviada_at: string | null
          estado: Database["public"]["Enums"]["estado_solicitud"]
          gestion_iniciada_at: string | null
          gestor_id: string | null
          id: string
          motivo_cancelacion: string | null
          proyecto_id: string | null
          solicitante_id: string
          tipo_itinerario: Database["public"]["Enums"]["tipo_itinerario"] | null
          updated_at: string
          version: number
        }
        SetofOptions: {
          from: "*"
          to: "solicitudes"
          isOneToOne: true
          isSetofReturn: false
        }
      }
    }
    Enums: {
      estado_importacion:
        | "validada"
        | "aplicada"
        | "rechazada"
        | "cancelada"
        | "fallida"
      estado_solicitud:
        | "borrador"
        | "pendiente"
        | "en_gestion"
        | "confirmada"
        | "cancelada"
      rol_usuario: "consultor" | "gestor" | "administrador"
      tipo_evento_solicitud:
        | "creacion"
        | "duplicacion"
        | "envio"
        | "edicion"
        | "asignacion"
        | "reasignacion"
        | "inicio_gestion"
        | "reserva_registrada"
        | "reserva_modificada"
        | "reserva_cancelada"
        | "servicio_cancelado"
        | "confirmacion"
        | "cancelacion"
        | "movimiento_financiero"
        | "adjunto_agregado"
        | "adjunto_retirado"
      tipo_importacion: "colaboradores" | "proyectos"
      tipo_itinerario: "solo_ida" | "ida_vuelta" | "multidestino"
      tipo_movimiento_costo: "compra" | "devolucion" | "penalidad" | "ajuste"
      tipo_notificacion:
        | "nueva_solicitud"
        | "solicitud_asignada"
        | "solicitud_confirmada"
        | "solicitud_modificada"
        | "solicitud_cancelada"
        | "viaje_proximo"
        | "documento_por_vencer"
        | "documento_vencido"
        | "solicitud_urgente"
      tipo_servicio: "vuelo" | "hotel" | "traslado"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {
      estado_importacion: [
        "validada",
        "aplicada",
        "rechazada",
        "cancelada",
        "fallida",
      ],
      estado_solicitud: [
        "borrador",
        "pendiente",
        "en_gestion",
        "confirmada",
        "cancelada",
      ],
      rol_usuario: ["consultor", "gestor", "administrador"],
      tipo_evento_solicitud: [
        "creacion",
        "duplicacion",
        "envio",
        "edicion",
        "asignacion",
        "reasignacion",
        "inicio_gestion",
        "reserva_registrada",
        "reserva_modificada",
        "reserva_cancelada",
        "servicio_cancelado",
        "confirmacion",
        "cancelacion",
        "movimiento_financiero",
        "adjunto_agregado",
        "adjunto_retirado",
      ],
      tipo_importacion: ["colaboradores", "proyectos"],
      tipo_itinerario: ["solo_ida", "ida_vuelta", "multidestino"],
      tipo_movimiento_costo: ["compra", "devolucion", "penalidad", "ajuste"],
      tipo_notificacion: [
        "nueva_solicitud",
        "solicitud_asignada",
        "solicitud_confirmada",
        "solicitud_modificada",
        "solicitud_cancelada",
        "viaje_proximo",
        "documento_por_vencer",
        "documento_vencido",
        "solicitud_urgente",
      ],
      tipo_servicio: ["vuelo", "hotel", "traslado"],
    },
  },
} as const
