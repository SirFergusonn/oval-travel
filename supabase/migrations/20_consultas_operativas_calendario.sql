BEGIN;

-- OVAL TRAVEL
-- 20_consultas_operativas_calendario.sql

-- =========================================
-- 1. INDICES OPERATIVOS
-- =========================================

CREATE INDEX IF NOT EXISTS
solicitud_viajeros_empleado_idx

ON public.solicitud_viajeros (
    empleado_id,
    solicitud_id
);

CREATE INDEX IF NOT EXISTS
servicios_calendario_idx

ON public.servicios (
    fecha_inicio,
    fecha_fin,
    tipo
)

WHERE NOT cancelado;

CREATE INDEX IF NOT EXISTS
solicitudes_solicitante_estado_idx

ON public.solicitudes (
    solicitante_id,
    estado,
    updated_at DESC
);

-- =========================================
-- 2. MIS VIAJES
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_mis_viajes(

    p_estado public.estado_solicitud DEFAULT NULL,
    p_busqueda TEXT DEFAULT '',
    p_limite INTEGER DEFAULT 30,
    p_offset INTEGER DEFAULT 0

)
RETURNS TABLE (

    solicitud_id UUID,
    consecutivo BIGINT,
    codigo_proyecto TEXT,
    nombre_proyecto TEXT,
    estado public.estado_solicitud,
    tipo_itinerario public.tipo_itinerario,
    soy_solicitante BOOLEAN,
    soy_viajero BOOLEAN,
    ciudad_origen TEXT,
    ciudad_destino TEXT,
    primera_fecha DATE,
    ultima_fecha DATE,
    cantidad_viajeros BIGINT,
    tiene_hotel BOOLEAN,
    tiene_traslado BOOLEAN,
    version BIGINT,
    updated_at TIMESTAMPTZ,
    total_resultados BIGINT

)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_empleado_id UUID;

BEGIN

    v_empleado_id :=
        private.exigir_usuario_activo();

    RETURN QUERY

    WITH visibles AS (

        SELECT

            s.*,

            s.solicitante_id = auth.uid()
                AS es_solicitante,

            EXISTS (

                SELECT 1

                FROM public.solicitud_viajeros v

                WHERE v.solicitud_id = s.id

                  AND v.empleado_id = v_empleado_id

            ) AS es_viajero

        FROM public.solicitudes s

        WHERE

            s.solicitante_id = auth.uid()

            OR (

                s.estado <> 'borrador'

                AND EXISTS (

                    SELECT 1

                    FROM public.solicitud_viajeros v

                    WHERE v.solicitud_id = s.id

                      AND v.empleado_id = v_empleado_id

                )

            )

    ),

    resumen AS (

        SELECT

            s.id AS solicitud_id,

            s.consecutivo,

            p.codigo AS codigo_proyecto,

            p.nombre AS nombre_proyecto,

            s.estado,

            s.tipo_itinerario,

            s.es_solicitante,

            s.es_viajero,

            vuelo.ciudad_origen,

            vuelo.ciudad_destino,

            fechas.primera_fecha,

            fechas.ultima_fecha,

            viajeros.cantidad_viajeros,

            COALESCE(
                fechas.tiene_hotel,
                FALSE
            ) AS tiene_hotel,

            COALESCE(
                fechas.tiene_traslado,
                FALSE
            ) AS tiene_traslado,

            s.version,

            s.updated_at

        FROM visibles s

        LEFT JOIN public.proyectos p

          ON p.id = s.proyecto_id

        LEFT JOIN LATERAL (

            SELECT

                se.ciudad_origen,

                se.ciudad_destino

            FROM public.servicios se

            WHERE se.solicitud_id = s.id

              AND se.tipo = 'vuelo'

              AND (

                  NOT se.cancelado

                  OR s.estado = 'cancelada'

              )

              AND (

                  s.es_solicitante

                  OR EXISTS (

                      SELECT 1

                      FROM public.servicio_viajeros sv

                      JOIN public.solicitud_viajeros v

                        ON v.id =
                            sv.solicitud_viajero_id

                      WHERE sv.servicio_id = se.id

                        AND v.empleado_id =
                            v_empleado_id

                  )

              )

            ORDER BY

                se.fecha_inicio NULLS LAST,

                se.hora_inicio NULLS LAST,

                se.orden,

                se.id

            LIMIT 1

        ) vuelo ON TRUE

        LEFT JOIN LATERAL (

            SELECT

                min(se.fecha_inicio)
                    AS primera_fecha,

                max(
                    COALESCE(
                        se.fecha_fin,
                        se.fecha_inicio
                    )
                ) AS ultima_fecha,

                bool_or(se.tipo = 'hotel')
                    AS tiene_hotel,

                bool_or(se.tipo = 'traslado')
                    AS tiene_traslado

            FROM public.servicios se

            WHERE se.solicitud_id = s.id

              AND (

                  NOT se.cancelado

                  OR s.estado = 'cancelada'

              )

              AND (

                  s.es_solicitante

                  OR EXISTS (

                      SELECT 1

                      FROM public.servicio_viajeros sv

                      JOIN public.solicitud_viajeros v

                        ON v.id =
                            sv.solicitud_viajero_id

                      WHERE sv.servicio_id = se.id

                        AND v.empleado_id =
                            v_empleado_id

                  )

              )

        ) fechas ON TRUE

        LEFT JOIN LATERAL (

            SELECT count(*) AS cantidad_viajeros

            FROM public.solicitud_viajeros v

            WHERE v.solicitud_id = s.id

        ) viajeros ON TRUE

    )

    SELECT

        r.solicitud_id,

        r.consecutivo,

        r.codigo_proyecto,

        r.nombre_proyecto,

        r.estado,

        r.tipo_itinerario,

        r.es_solicitante,

        r.es_viajero,

        r.ciudad_origen,

        r.ciudad_destino,

        r.primera_fecha,

        r.ultima_fecha,

        r.cantidad_viajeros,

        r.tiene_hotel,

        r.tiene_traslado,

        r.version,

        r.updated_at,

        count(*) OVER ()

    FROM resumen r

    WHERE (

        p_estado IS NULL

        OR r.estado = p_estado

    )

    AND concat_ws(

        ' ',

        'OV-' || lpad(
            r.consecutivo::TEXT,
            greatest(
                4,
                length(r.consecutivo::TEXT)
            ),
            '0'
        ),

        r.codigo_proyecto,

        r.nombre_proyecto,

        r.ciudad_origen,

        r.ciudad_destino

    ) ILIKE

        '%' || COALESCE(p_busqueda, '') || '%'

    ORDER BY

        r.updated_at DESC,

        r.solicitud_id

    LIMIT greatest(
        1,
        least(COALESCE(p_limite, 30), 100)
    )

    OFFSET greatest(
        COALESCE(p_offset, 0),
        0
    );

END;
$$;

-- =========================================
-- 3. RESUMEN DEL INICIO PERSONAL
-- =========================================

CREATE OR REPLACE FUNCTION
public.resumen_mis_viajes()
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

    WITH visibles AS (

        SELECT s.*

        FROM public.solicitudes s

        WHERE

            s.solicitante_id = auth.uid()

            OR (

                s.estado <> 'borrador'

                AND EXISTS (

                    SELECT 1

                    FROM public.solicitud_viajeros v

                    WHERE v.solicitud_id = s.id

                      AND v.empleado_id =
                          v_empleado_id

                )

            )

    )

    SELECT jsonb_build_object(

        'borradores',

            count(*) FILTER (
                WHERE s.estado = 'borrador'
            ),

        'pendientes',

            count(*) FILTER (
                WHERE s.estado = 'pendiente'
            ),

        'en_gestion',

            count(*) FILTER (
                WHERE s.estado = 'en_gestion'
            ),

        'confirmadas',

            count(*) FILTER (
                WHERE s.estado = 'confirmada'
            ),

        'canceladas',

            count(*) FILTER (
                WHERE s.estado = 'cancelada'
            ),

        'viajes_proximos',

            count(*) FILTER (

                WHERE s.estado = 'confirmada'

                  AND EXISTS (

                      SELECT 1

                      FROM public.servicios se

                      WHERE se.solicitud_id = s.id

                        AND se.tipo = 'vuelo'

                        AND NOT se.cancelado

                        AND se.fecha_inicio >=

                            timezone(
                                'America/Bogota',
                                now()
                            )::DATE

                        AND EXISTS (

                            SELECT 1

                            FROM public.servicio_viajeros sv

                            JOIN public.solicitud_viajeros v

                              ON v.id =
                                  sv.solicitud_viajero_id

                            WHERE sv.servicio_id = se.id

                              AND v.empleado_id =
                                  v_empleado_id

                        )

                  )

            )

    )

    INTO v_resultado

    FROM visibles s;

    RETURN v_resultado;

END;
$$;

-- =========================================
-- 4. CONSULTA SEGURA DE SERVICIOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.detalle_servicios_visibles(

    p_solicitud_id UUID

)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(

                'id', se.id,

                'tipo', se.tipo,

                'orden', se.orden,

                'ciudad_origen',
                    se.ciudad_origen,

                'ciudad_destino',
                    se.ciudad_destino,

                'pais_origen',
                    se.pais_origen,

                'pais_destino',
                    se.pais_destino,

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

                'franja_horaria_preferida',
                    se.franja_horaria_preferida,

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

                'cantidad_habitaciones',
                    se.cantidad_habitaciones,

                'servicios_hotel',
                    se.servicios_hotel,

                'preferencia_hotel',
                    se.preferencia_hotel,

                'sentido_traslado',
                    se.sentido_traslado,

                'tipo_transporte',
                    se.tipo_transporte,

                'direccion_recogida',

                    CASE

                        WHEN private.es_gestor()

                          OR EXISTS (

                              SELECT 1

                              FROM public.servicio_viajeros sv

                              JOIN public.solicitud_viajeros v

                                ON v.id =
                                    sv.solicitud_viajero_id

                              WHERE sv.servicio_id = se.id

                                AND v.empleado_id =
                                    private.empleado_actual()

                          )

                        THEN se.direccion_recogida

                        ELSE NULL

                    END,

                'direccion_destino',

                    CASE

                        WHEN private.es_gestor()

                          OR EXISTS (

                              SELECT 1

                              FROM public.servicio_viajeros sv

                              JOIN public.solicitud_viajeros v

                                ON v.id =
                                    sv.solicitud_viajero_id

                              WHERE sv.servicio_id = se.id

                                AND v.empleado_id =
                                    private.empleado_actual()

                          )

                        THEN se.direccion_destino

                        ELSE NULL

                    END,

                'observaciones',

                    CASE

                        WHEN private.es_gestor()

                          OR EXISTS (

                              SELECT 1

                              FROM public.solicitudes s

                              WHERE s.id =
                                  se.solicitud_id

                                AND s.solicitante_id =
                                    auth.uid()

                          )

                        THEN se.observaciones

                        ELSE NULL

                    END,

                'cancelado',
                    se.cancelado,

                'gestionado',

                    CASE

                        WHEN se.cancelado
                        THEN FALSE

                        WHEN private.es_gestor()
                        THEN private.servicio_cubierto(
                            se.id
                        )

                        ELSE NULL

                    END,

                'noches',

                    CASE

                        WHEN se.tipo = 'hotel'

                        THEN
                            se.fecha_fin -
                            se.fecha_inicio

                        ELSE NULL

                    END

            )

            ORDER BY

                se.fecha_inicio NULLS LAST,

                se.hora_inicio NULLS LAST,

                se.orden,

                se.id

        ),

        '[]'::JSONB

    )

    FROM public.servicios se

    WHERE se.solicitud_id = p_solicitud_id

      AND private.puede_ver_servicio(se.id);

$$;

-- =========================================
-- 5. DETALLE DE SOLICITUD
-- =========================================

CREATE OR REPLACE FUNCTION
public.detalle_solicitud(

    p_solicitud_id UUID

)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_empleado_id UUID;

    v_es_gestor BOOLEAN;

    v_es_solicitante BOOLEAN;

    v_proyecto JSONB;

    v_viajeros JSONB;

    v_asignaciones JSONB;

    v_historial JSONB;

    v_reservas JSONB;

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

    SELECT *

    INTO v_solicitud

    FROM public.solicitudes

    WHERE id = p_solicitud_id;

    v_es_gestor :=
        private.es_gestor();

    v_es_solicitante :=

        v_solicitud.solicitante_id =
            auth.uid();

    SELECT jsonb_build_object(

        'id', p.id,

        'codigo', p.codigo,

        'nombre', p.nombre,

        'activo', p.activo

    )

    INTO v_proyecto

    FROM public.proyectos p

    WHERE p.id = v_solicitud.proyecto_id;

    -- Identificacion minima de viajeros.

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(

                'solicitud_viajero_id', v.id,

                'empleado_id', e.id,

                'nombre', e.nombre,

                'soy_yo',

                    e.id = v_empleado_id

            )

            ORDER BY e.nombre, v.id

        ),

        '[]'::JSONB

    )

    INTO v_viajeros

    FROM public.solicitud_viajeros v

    JOIN public.empleados e

      ON e.id = v.empleado_id

    WHERE v.solicitud_id = p_solicitud_id

      AND (

          v_es_gestor

          OR v_es_solicitante

          OR v.empleado_id = v_empleado_id

      );

    -- Preferencias por servicio.

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(

                'servicio_id',
                    sv.servicio_id,

                'solicitud_viajero_id',
                    sv.solicitud_viajero_id,

                'empleado_id',
                    v.empleado_id,

                'equipaje_mochila',
                    sv.equipaje_mochila,

                'equipaje_10kg',
                    sv.equipaje_10kg,

                'equipaje_15kg',
                    sv.equipaje_15kg,

                'equipaje_23kg',
                    sv.equipaje_23kg,

                'preferencia_asiento',
                    sv.preferencia_asiento,

                'asiento_asignado',

                    CASE

                        WHEN v_es_gestor

                          OR v.empleado_id =
                              v_empleado_id

                        THEN sv.asiento_asignado

                        ELSE NULL

                    END

            )

        ),

        '[]'::JSONB

    )

    INTO v_asignaciones

    FROM public.servicio_viajeros sv

    JOIN public.solicitud_viajeros v

      ON v.id = sv.solicitud_viajero_id

    WHERE sv.solicitud_id = p_solicitud_id

      AND (

          v_es_gestor

          OR v_es_solicitante

          OR v.empleado_id = v_empleado_id

      );

    -- Historial sin datos administrativos
    -- ni contenido sensible para consultores.

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(

                'evento', h.evento,

                'descripcion',

                    CASE

                        WHEN v_es_gestor
                        THEN h.descripcion

                        ELSE h.evento::TEXT

                    END,

                'estado_anterior',
                    h.estado_anterior,

                'estado_nuevo',
                    h.estado_nuevo,

                'created_at',
                    h.created_at

            )

            ORDER BY h.created_at DESC, h.id

        ),

        '[]'::JSONB

    )

    INTO v_historial

    FROM public.historial_solicitudes h

    WHERE h.solicitud_id = p_solicitud_id

      AND (

          v_es_gestor

          OR (

              NOT h.solo_administrativo

              AND v_es_solicitante

          )

      );

    -- Reservas completas exclusivamente
    -- para el equipo administrativo.

    IF v_es_gestor THEN

        SELECT COALESCE(

            jsonb_agg(

                jsonb_build_object(

                    'id', r.id,

                    'tipo', r.tipo,

                    'proveedor', r.proveedor,

                    'localizador', r.localizador,

                    'fecha_reserva', r.fecha_reserva,

                    'tarifa_corporativa',
                        r.tarifa_corporativa,

                    'instrucciones',
                        r.instrucciones,

                    'observaciones_administrativas',
                        r.observaciones_administrativas,

                    'cancelada', r.cancelada,

                    'servicios',

                        (

                            SELECT COALESCE(

                                jsonb_agg(rs.servicio_id),

                                '[]'::JSONB

                            )

                            FROM public.reserva_servicios rs

                            WHERE rs.reserva_id = r.id

                        ),

                    'viajeros',

                        (

                            SELECT COALESCE(

                                jsonb_agg(

                                    jsonb_build_object(

                                        'servicio_id',
                                            rv.servicio_id,

                                        'solicitud_viajero_id',
                                            rv.solicitud_viajero_id,

                                        'asiento_asignado',
                                            rv.asiento_asignado

                                    )

                                ),

                                '[]'::JSONB

                            )

                            FROM public.reserva_servicio_viajeros rv

                            WHERE rv.reserva_id = r.id

                        ),

                    'cantidad_adjuntos',

                        (

                            SELECT count(*)

                            FROM public.adjuntos a

                            WHERE a.reserva_id = r.id

                              AND a.estado_archivo =
                                  'disponible'

                        )

                )

                ORDER BY r.created_at, r.id

            ),

            '[]'::JSONB

        )

        INTO v_reservas

        FROM public.reservas r

        WHERE r.solicitud_id = p_solicitud_id;

    ELSE

        v_reservas := '[]'::JSONB;

    END IF;

    RETURN jsonb_build_object(

        'id', v_solicitud.id,

        'consecutivo', v_solicitud.consecutivo,

        'estado', v_solicitud.estado,

        'tipo_itinerario',
            v_solicitud.tipo_itinerario,

        'version', v_solicitud.version,

        'proyecto', v_proyecto,

        'soy_solicitante', v_es_solicitante,

        'puedo_gestionar', v_es_gestor,

        'puedo_editar',

            v_es_solicitante

            AND v_solicitud.estado IN (
                'borrador',
                'pendiente'
            ),

        'comentarios',

            CASE

                WHEN v_es_gestor
                  OR v_es_solicitante

                THEN v_solicitud.comentarios

                ELSE NULL

            END,

        'enviada_at',
            v_solicitud.enviada_at,

        'confirmada_at',
            v_solicitud.confirmada_at,

        'viajeros', v_viajeros,

        'servicios',

            private.detalle_servicios_visibles(
                p_solicitud_id
            ),

        'asignaciones', v_asignaciones,

        'reservas', v_reservas,

        'historial', v_historial

    );

END;
$$;

-- =========================================
-- 6. CALENDARIO ADMINISTRATIVO
-- =========================================

CREATE OR REPLACE FUNCTION
public.calendario_administrativo(

    p_desde DATE,
    p_hasta DATE,
    p_proyecto_id UUID DEFAULT NULL,
    p_empleado_id UUID DEFAULT NULL,
    p_tipo public.tipo_servicio DEFAULT NULL,
    p_estado public.estado_solicitud DEFAULT NULL

)
RETURNS TABLE (

    servicio_id UUID,
    solicitud_id UUID,
    consecutivo BIGINT,
    codigo_proyecto TEXT,
    nombre_proyecto TEXT,
    estado public.estado_solicitud,
    tipo public.tipo_servicio,
    titulo TEXT,
    fecha_inicio DATE,
    fecha_fin DATE,
    hora_inicio TIME,
    hora_fin TIME,
    zona_horaria_inicio TEXT,
    zona_horaria_fin TEXT,
    viajeros JSONB,
    gestionado BOOLEAN

)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    IF p_desde IS NULL

       OR p_hasta IS NULL

       OR NOT isfinite(p_desde)

       OR NOT isfinite(p_hasta)

       OR p_hasta < p_desde

       OR p_hasta - p_desde > 366

    THEN

        RAISE EXCEPTION
            'Rango de calendario invalido';

    END IF;

    RETURN QUERY

    SELECT

        se.id,

        s.id,

        s.consecutivo,

        p.codigo,

        p.nombre,

        s.estado,

        se.tipo,

        CASE

            WHEN se.tipo = 'vuelo'

            THEN concat_ws(

                ' - ',

                se.ciudad_origen,

                se.ciudad_destino

            )

            WHEN se.tipo = 'hotel'

            THEN COALESCE(

                se.nombre_hotel,

                se.ciudad_destino,

                'Alojamiento'

            )

            ELSE

                CASE

                    WHEN se.sentido_traslado =
                        'hacia_aeropuerto'

                    THEN 'Traslado al aeropuerto'

                    ELSE 'Traslado desde el aeropuerto'

                END

        END,

        se.fecha_inicio,

        COALESCE(
            se.fecha_fin,
            se.fecha_inicio
        ),

        se.hora_inicio,

        se.hora_fin,

        se.zona_horaria_inicio,

        se.zona_horaria_fin,

        COALESCE(

            (

                SELECT jsonb_agg(

                    jsonb_build_object(

                        'empleado_id', e.id,

                        'nombre', e.nombre

                    )

                    ORDER BY e.nombre, e.id

                )

                FROM public.servicio_viajeros sv

                JOIN public.solicitud_viajeros v

                  ON v.id =
                      sv.solicitud_viajero_id

                JOIN public.empleados e

                  ON e.id = v.empleado_id

                WHERE sv.servicio_id = se.id

            ),

            '[]'::JSONB

        ),

        private.servicio_cubierto(se.id)

    FROM public.servicios se

    JOIN public.solicitudes s

      ON s.id = se.solicitud_id

    JOIN public.proyectos p

      ON p.id = s.proyecto_id

    WHERE NOT se.cancelado

      AND s.estado IN (

          'pendiente',

          'en_gestion',

          'confirmada'

      )

      AND se.fecha_inicio <= p_hasta

      AND (

          CASE

              WHEN se.tipo = 'hotel'

               AND se.fecha_fin IS NOT NULL

              THEN se.fecha_fin

              ELSE COALESCE(

                  se.fecha_fin,

                  se.fecha_inicio

              )

          END

      ) >= p_desde

      AND (

          p_proyecto_id IS NULL

          OR s.proyecto_id = p_proyecto_id

      )

      AND (

          p_tipo IS NULL

          OR se.tipo = p_tipo

      )

      AND (

          p_estado IS NULL

          OR s.estado = p_estado

      )

      AND (

          p_empleado_id IS NULL

          OR EXISTS (

              SELECT 1

              FROM public.servicio_viajeros sv

              JOIN public.solicitud_viajeros v

                ON v.id =
                    sv.solicitud_viajero_id

              WHERE sv.servicio_id = se.id

                AND v.empleado_id =
                    p_empleado_id

          )

      )

    ORDER BY

        se.fecha_inicio,

        se.hora_inicio NULLS LAST,

        se.orden,

        se.id;

END;
$$;

-- =========================================
-- 7. INDICADORES ADMINISTRATIVOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.resumen_operativo_admin()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_resultado JSONB;

BEGIN

    PERFORM private.exigir_gestor();

    SELECT jsonb_build_object(

        'pendientes',

            count(*) FILTER (
                WHERE s.estado = 'pendiente'
            ),

        'en_gestion',

            count(*) FILTER (
                WHERE s.estado = 'en_gestion'
            ),

        'sin_asignar',

            count(*) FILTER (

                WHERE s.estado IN (
                    'pendiente',
                    'en_gestion'
                )

                  AND s.gestor_id IS NULL

            ),

        'asignadas_a_mi',

            count(*) FILTER (

                WHERE s.estado IN (
                    'pendiente',
                    'en_gestion'
                )

                  AND s.gestor_id = auth.uid()

            ),

        'confirmadas',

            count(*) FILTER (
                WHERE s.estado = 'confirmada'
            ),

        'requieren_atencion',

            count(*) FILTER (

                WHERE s.estado IN (
                    'pendiente',
                    'en_gestion'
                )

                  AND EXISTS (

                      SELECT 1

                      FROM public.servicios se

                      WHERE se.solicitud_id = s.id

                        AND NOT se.cancelado

                        AND NOT private.servicio_cubierto(
                            se.id
                        )

                        AND se.fecha_inicio <=

                            timezone(
                                'America/Bogota',
                                now()
                            )::DATE + 2

                  )

            )

    )

    INTO v_resultado

    FROM public.solicitudes s;

    RETURN v_resultado;

END;
$$;

-- =========================================
-- 8. PANEL DE VENCIMIENTOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_alertas_documentales(

    p_estado TEXT DEFAULT 'todos',
    p_busqueda TEXT DEFAULT '',
    p_limite INTEGER DEFAULT 100,
    p_offset INTEGER DEFAULT 0

)
RETURNS TABLE (

    documento_id UUID,
    empleado_id UUID,
    nombre TEXT,
    tipo TEXT,
    pais TEXT,
    fecha_vencimiento DATE,
    estado TEXT,
    dias_restantes INTEGER,
    total_resultados BIGINT

)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    IF p_estado IS NULL

       OR p_estado NOT IN (

           'todos',

           'vencido',

           'por_vencer',

           'sin_vencimiento_registrado'

       )

    THEN

        RAISE EXCEPTION
            'Filtro documental invalido';

    END IF;

    RETURN QUERY

    WITH documentos AS (

        SELECT

            d.id AS documento_id,

            e.id AS empleado_id,

            e.nombre,

            d.tipo,

            d.pais,

            d.fecha_vencimiento,

            private.estado_documento(

                d.fecha_vencimiento,

                d.activo

            ) AS estado,

            d.fecha_vencimiento -

                timezone(
                    'America/Bogota',
                    now()
                )::DATE

                AS dias_restantes

        FROM public.documentos_viaje d

        JOIN public.empleados e

          ON e.id = d.empleado_id

        WHERE d.activo

          AND e.activo

          AND e.nombre ILIKE

              '%' || COALESCE(p_busqueda, '') || '%'

    )

    SELECT

        d.documento_id,

        d.empleado_id,

        d.nombre,

        d.tipo,

        d.pais,

        d.fecha_vencimiento,

        d.estado,

        d.dias_restantes,

        count(*) OVER ()

    FROM documentos d

    WHERE d.estado IN (

        'vencido',

        'por_vencer',

        'sin_vencimiento_registrado'

    )

    AND (

        p_estado = 'todos'

        OR d.estado = p_estado

    )

    ORDER BY

        d.dias_restantes NULLS LAST,

        d.nombre,

        d.documento_id

    LIMIT greatest(
        1,
        least(COALESCE(p_limite, 100), 500)
    )

    OFFSET greatest(
        COALESCE(p_offset, 0),
        0
    );

END;
$$;

-- =========================================
-- 9. SELECTOR DE PROYECTOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_proyectos_elegibles(

    p_busqueda TEXT DEFAULT '',

    p_limite INTEGER DEFAULT 50

)
RETURNS TABLE (

    proyecto_id UUID,

    codigo TEXT,

    nombre TEXT

)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_usuario_activo();

    RETURN QUERY

    SELECT

        p.id,

        p.codigo,

        p.nombre

    FROM public.proyectos p

    WHERE p.activo

      AND concat_ws(

          ' ',

          p.codigo,

          p.nombre

      ) ILIKE

          '%' || COALESCE(p_busqueda, '') || '%'

    ORDER BY

        p.codigo,

        p.nombre,

        p.id

    LIMIT greatest(
        1,
        least(COALESCE(p_limite, 50), 200)
    );

END;
$$;

-- =========================================
-- 10. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION

    private.detalle_servicios_visibles(UUID)

FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION

    public.listar_mis_viajes(

        public.estado_solicitud,
        TEXT,
        INTEGER,
        INTEGER

    ),

    public.resumen_mis_viajes(),

    public.detalle_solicitud(UUID),

    public.calendario_administrativo(

        DATE,
        DATE,
        UUID,
        UUID,
        public.tipo_servicio,
        public.estado_solicitud

    ),

    public.resumen_operativo_admin(),

    public.listar_alertas_documentales(

        TEXT,
        TEXT,
        INTEGER,
        INTEGER

    ),

    public.listar_proyectos_elegibles(

        TEXT,
        INTEGER

    )

FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION

    public.listar_mis_viajes(

        public.estado_solicitud,
        TEXT,
        INTEGER,
        INTEGER

    ),

    public.resumen_mis_viajes(),

    public.detalle_solicitud(UUID),

    public.calendario_administrativo(

        DATE,
        DATE,
        UUID,
        UUID,
        public.tipo_servicio,
        public.estado_solicitud

    ),

    public.resumen_operativo_admin(),

    public.listar_alertas_documentales(

        TEXT,
        TEXT,
        INTEGER,
        INTEGER

    ),

    public.listar_proyectos_elegibles(

        TEXT,
        INTEGER

    )

TO authenticated;

COMMIT;