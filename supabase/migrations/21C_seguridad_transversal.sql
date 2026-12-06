BEGIN;

-- OVAL TRAVEL
-- 21C_seguridad_transversal.sql

-- =========================================
-- 1. RESTRINGIR ACCESO DIRECTO A DATOS
-- =========================================

REVOKE SELECT ON TABLE

    public.empleados,
    public.profiles,
    public.documentos_viaje,
    public.solicitudes,
    public.solicitud_viajeros,
    public.servicios,
    public.servicio_viajeros,
    public.reservas,
    public.reserva_servicios,
    public.reserva_servicio_viajeros,
    public.adjuntos,
    public.movimientos_costos,
    public.historial_solicitudes,
    public.historial_importaciones,
    public.historial_administrativo

FROM PUBLIC, anon, authenticated;

-- Las consultas operativas se realizan
-- mediante funciones RPC autorizadas.
-- Las politicas RLS existentes se conservan.

-- =========================================
-- 2. PROTEGER IDENTIDAD CORPORATIVA
-- =========================================

CREATE OR REPLACE FUNCTION
private.proteger_identidad_corporativa()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    IF NEW.email IS DISTINCT FROM OLD.email

       AND EXISTS (

           SELECT 1

           FROM public.profiles p

           WHERE p.id = OLD.id

       )

    THEN

        RAISE EXCEPTION

            'El correo corporativo no puede modificarse directamente'

            USING ERRCODE = '42501';

    END IF;

    RETURN NEW;

END;
$$;

DROP TRIGGER IF EXISTS
oval_proteger_identidad_corporativa
ON auth.users;

CREATE TRIGGER
oval_proteger_identidad_corporativa

BEFORE UPDATE OF email
ON auth.users

FOR EACH ROW

EXECUTE FUNCTION
private.proteger_identidad_corporativa();

-- =========================================
-- 3. CONSULTAR RESERVAS PERSONALES
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_mis_reservas(

    p_solicitud_id UUID

)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_empleado_id UUID;

    v_resultado JSONB;

BEGIN

    v_empleado_id :=
        private.exigir_usuario_activo();

    IF NOT private.puede_ver_solicitud(
        p_solicitud_id
    ) THEN

        RAISE EXCEPTION

            'Solicitud no disponible'

            USING ERRCODE = '42501';

    END IF;

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(

                'reserva_id', r.id,

                'tipo', r.tipo,

                'proveedor', r.proveedor,

                'fecha_reserva', r.fecha_reserva,

                'localizador',

                    CASE

                        WHEN NOT EXISTS (

                            SELECT 1

                            FROM public.reserva_servicio_viajeros rv2

                            JOIN public.solicitud_viajeros v2

                              ON v2.id =
                                  rv2.solicitud_viajero_id

                            WHERE rv2.reserva_id = r.id

                              AND v2.empleado_id <>
                                  v_empleado_id

                        )

                        THEN r.localizador

                        ELSE NULL

                    END,

                'reserva_compartida',

                    EXISTS (

                        SELECT 1

                        FROM public.reserva_servicio_viajeros rv2

                        JOIN public.solicitud_viajeros v2

                          ON v2.id =
                              rv2.solicitud_viajero_id

                        WHERE rv2.reserva_id = r.id

                          AND v2.empleado_id <>
                              v_empleado_id

                    ),

                'servicios',

                    (

                        SELECT COALESCE(

                            jsonb_agg(

                                jsonb_build_object(

                                    'servicio_id',
                                        se.id,

                                    'tipo',
                                        se.tipo,

                                    'ciudad_origen',
                                        se.ciudad_origen,

                                    'ciudad_destino',
                                        se.ciudad_destino,

                                    'aeropuerto_origen',
                                        se.aeropuerto_origen,

                                    'aeropuerto_destino',
                                        se.aeropuerto_destino,

                                    'fecha_inicio',
                                        se.fecha_inicio,

                                    'fecha_fin',
                                        se.fecha_fin,

                                    'hora_inicio',
                                        se.hora_inicio,

                                    'hora_fin',
                                        se.hora_fin,

                                    'zona_horaria_inicio',
                                        se.zona_horaria_inicio,

                                    'zona_horaria_fin',
                                        se.zona_horaria_fin,

                                    'aerolinea',
                                        se.aerolinea,

                                    'numero_vuelo',
                                        se.numero_vuelo,

                                    'nombre_hotel',
                                        se.nombre_hotel,

                                    'direccion_hotel',
                                        se.direccion_hotel,

                                    'tipo_habitacion',
                                        se.tipo_habitacion,

                                    'tipo_transporte',
                                        se.tipo_transporte,

                                    'sentido_traslado',
                                        se.sentido_traslado,

                                    'asiento_asignado',
                                        rv.asiento_asignado,

                                    'equipaje_mochila',
                                        sv.equipaje_mochila,

                                    'equipaje_10kg',
                                        sv.equipaje_10kg,

                                    'equipaje_15kg',
                                        sv.equipaje_15kg,

                                    'equipaje_23kg',
                                        sv.equipaje_23kg

                                )

                                ORDER BY

                                    se.fecha_inicio,

                                    se.hora_inicio,

                                    se.orden

                            ),

                            '[]'::JSONB

                        )

                        FROM public.reserva_servicio_viajeros rv

                        JOIN public.solicitud_viajeros v

                          ON v.id =
                              rv.solicitud_viajero_id

                        JOIN public.servicios se

                          ON se.id = rv.servicio_id

                        JOIN public.servicio_viajeros sv

                          ON sv.servicio_id = rv.servicio_id

                         AND sv.solicitud_viajero_id =
                             rv.solicitud_viajero_id

                        WHERE rv.reserva_id = r.id

                          AND v.empleado_id =
                              v_empleado_id

                          AND NOT se.cancelado

                    )

            )

            ORDER BY r.created_at, r.id

        ),

        '[]'::JSONB

    )

    INTO v_resultado

    FROM public.reservas r

    JOIN public.solicitudes s

      ON s.id = r.solicitud_id

    WHERE r.solicitud_id = p_solicitud_id

      AND NOT r.cancelada

      AND s.estado IN (

          'en_gestion',

          'confirmada'

      )

      AND EXISTS (

          SELECT 1

          FROM public.reserva_servicio_viajeros rv

          JOIN public.solicitud_viajeros v

            ON v.id =
                rv.solicitud_viajero_id

          JOIN public.servicios se

            ON se.id = rv.servicio_id

          WHERE rv.reserva_id = r.id

            AND v.empleado_id =
                v_empleado_id

            AND NOT se.cancelado

      );

    RETURN v_resultado;

END;
$$;

-- =========================================
-- 4. PERMISOS DE FUNCIONES
-- =========================================

REVOKE ALL ON FUNCTION

    private.proteger_identidad_corporativa()

FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION

    public.listar_mis_reservas(UUID)

FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION

    public.listar_mis_reservas(UUID)

TO authenticated;

-- =========================================
-- 5. COMPROBAR RESTRICCIONES
-- =========================================

DO $$
DECLARE

    v_tabla TEXT;

BEGIN

    FOREACH v_tabla IN ARRAY ARRAY[

        'empleados',
        'profiles',
        'documentos_viaje',
        'solicitudes',
        'solicitud_viajeros',
        'servicios',
        'servicio_viajeros',
        'reservas',
        'reserva_servicios',
        'reserva_servicio_viajeros',
        'adjuntos',
        'movimientos_costos',
        'historial_solicitudes',
        'historial_importaciones',
        'historial_administrativo'

    ]

    LOOP

        IF has_any_column_privilege(

            'authenticated',

            'public.' || v_tabla,

            'SELECT'

        )

        OR has_any_column_privilege(

            'anon',

            'public.' || v_tabla,

            'SELECT'

        )

        THEN

            RAISE EXCEPTION

                'Persisten permisos de lectura sobre %',

                v_tabla;

        END IF;

    END LOOP;

END;
$$;

COMMIT;