BEGIN;

-- OVAL TRAVEL
-- 17_motor_notificaciones_alertas.sql

-- =========================================
-- 1. INDICES DE NOTIFICACIONES
-- =========================================

CREATE INDEX notificaciones_destinatario_fecha_idx

ON public.notificaciones (
    destinatario_id,
    created_at DESC
);

CREATE INDEX notificaciones_no_leidas_idx

ON public.notificaciones (
    destinatario_id,
    created_at DESC
)

WHERE leida_at IS NULL;

CREATE INDEX documentos_vencimiento_activos_idx

ON public.documentos_viaje (
    fecha_vencimiento
)

WHERE activo
  AND fecha_vencimiento IS NOT NULL;

-- =========================================
-- 2. CONSULTAR NOTIFICACIONES
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_mis_notificaciones(

    p_solo_no_leidas BOOLEAN DEFAULT FALSE,
    p_tipo public.tipo_notificacion DEFAULT NULL,
    p_limite INTEGER DEFAULT 30,
    p_offset INTEGER DEFAULT 0

)
RETURNS TABLE (

    notificacion_id UUID,
    solicitud_id UUID,
    documento_id UUID,
    tipo public.tipo_notificacion,
    titulo TEXT,
    mensaje TEXT,
    leida_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ,
    total_resultados BIGINT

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

        n.id,
        n.solicitud_id,
        n.documento_id,
        n.tipo,
        n.titulo,
        n.mensaje,
        n.leida_at,
        n.created_at,

        count(*) OVER ()

    FROM public.notificaciones n

    WHERE n.destinatario_id = auth.uid()

      AND (

          NOT COALESCE(
              p_solo_no_leidas,
              FALSE
          )

          OR n.leida_at IS NULL

      )

      AND (

          p_tipo IS NULL
          OR n.tipo = p_tipo

      )

    ORDER BY

        n.created_at DESC,
        n.id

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
-- 3. CONTADOR DE NOTIFICACIONES
-- =========================================

CREATE OR REPLACE FUNCTION
public.contar_notificaciones_no_leidas()
RETURNS BIGINT
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_total BIGINT;

BEGIN

    PERFORM private.exigir_usuario_activo();

    SELECT count(*)

    INTO v_total

    FROM public.notificaciones

    WHERE destinatario_id = auth.uid()

      AND leida_at IS NULL;

    RETURN v_total;

END;
$$;

-- =========================================
-- 4. NOTIFICACIONES DOCUMENTALES
-- =========================================

CREATE OR REPLACE FUNCTION
private.notificar_documento(

    p_destinatario UUID,
    p_documento_id UUID,
    p_tipo public.tipo_notificacion,
    p_titulo TEXT,
    p_mensaje TEXT,
    p_clave TEXT

)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_insertados INTEGER;

BEGIN

    IF p_tipo NOT IN (

        'documento_por_vencer',
        'documento_vencido'

    ) THEN

        RAISE EXCEPTION
            'Tipo de alerta documental invalido';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM public.profiles p

        WHERE p.id = p_destinatario

          AND private.empleado_elegible(
              p.empleado_id
          )

    ) THEN

        RETURN 0;

    END IF;

    INSERT INTO public.notificaciones (

        destinatario_id,
        documento_id,
        tipo,
        titulo,
        mensaje,
        clave_evento

    )

    VALUES (

        p_destinatario,
        p_documento_id,
        p_tipo,
        p_titulo,
        p_mensaje,
        p_clave

    )

    ON CONFLICT (
        destinatario_id,
        clave_evento
    )

    DO NOTHING;

    GET DIAGNOSTICS
        v_insertados = ROW_COUNT;

    RETURN v_insertados;

END;
$$;

-- =========================================
-- 5. GENERAR ALERTAS DOCUMENTALES
-- =========================================

CREATE OR REPLACE FUNCTION
private.generar_alertas_documentales()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_documento RECORD;

    v_destinatario RECORD;

    v_hoy DATE;

    v_tipo public.tipo_notificacion;

    v_titulo TEXT;

    v_mensaje TEXT;

    v_clave TEXT;

    v_total INTEGER := 0;

BEGIN

    v_hoy :=
        timezone(
            'America/Bogota',
            now()
        )::DATE;

    FOR v_documento IN

        SELECT

            d.id,
            d.empleado_id,
            d.tipo,
            d.fecha_vencimiento,
            e.nombre

        FROM public.documentos_viaje d

        JOIN public.empleados e

          ON e.id = d.empleado_id

        WHERE d.activo

          AND e.activo

          AND d.fecha_vencimiento IS NOT NULL

          AND d.fecha_vencimiento <=
              v_hoy + 180

    LOOP

        IF v_documento.fecha_vencimiento
           < v_hoy

        THEN

            v_tipo := 'documento_vencido';

            v_titulo :=
                'Documento de viaje vencido';

        ELSE

            v_tipo := 'documento_por_vencer';

            v_titulo :=
                'Documento proximo a vencer';

        END IF;

        -- Una alerta por documento,
        -- vencimiento y tipo de evento.

        v_clave :=

            v_tipo::TEXT || ':' ||

            v_documento.id::TEXT || ':' ||

            v_documento.fecha_vencimiento::TEXT;

        FOR v_destinatario IN

            SELECT

                p.id,
                p.empleado_id

            FROM public.profiles p

            WHERE private.empleado_elegible(
                p.empleado_id
            )

              AND (

                  p.empleado_id =
                      v_documento.empleado_id

                  OR p.rol IN (
                      'gestor',
                      'administrador'
                  )

              )

        LOOP

            IF v_destinatario.empleado_id =
               v_documento.empleado_id

            THEN

                v_mensaje :=

                    'Revisa la vigencia de tu ' ||

                    v_documento.tipo ||

                    ' con el equipo administrativo.';

            ELSE

                v_mensaje :=

                    'Revisa el documento de viaje de ' ||

                    v_documento.nombre || '.';

            END IF;

            v_total := v_total +

                private.notificar_documento(

                    v_destinatario.id,

                    v_documento.id,

                    v_tipo,

                    v_titulo,

                    v_mensaje,

                    v_clave

                );

        END LOOP;

    END LOOP;

    RETURN v_total;

END;
$$;

-- =========================================
-- 6. CALCULAR SALIDA DE UN VUELO
-- =========================================

CREATE OR REPLACE FUNCTION
private.instante_salida_vuelo(

    p_fecha DATE,
    p_hora TIME,
    p_zona TEXT

)
RETURNS TIMESTAMPTZ
LANGUAGE sql
STABLE
SET search_path = ''
AS $$

    SELECT CASE

        WHEN p_fecha IS NULL

          OR p_hora IS NULL

          OR p_zona IS NULL

        THEN NULL

        WHEN NOT EXISTS (

            SELECT 1

            FROM pg_catalog.pg_timezone_names

            WHERE name = p_zona

        )

        THEN NULL

        ELSE

            (p_fecha + p_hora)

            AT TIME ZONE p_zona

    END;

$$;

-- =========================================
-- 7. ALERTAS DE VIAJES PROXIMOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.generar_alertas_viajes()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_viaje RECORD;

    v_insertados INTEGER;

    v_total INTEGER := 0;

BEGIN

    FOR v_viaje IN

        WITH vuelos AS (

            SELECT

                s.id AS solicitud_id,

                se.id AS servicio_id,

                p.id AS destinatario_id,

                private.instante_salida_vuelo(

                    se.fecha_inicio,

                    se.hora_inicio,

                    se.zona_horaria_inicio

                ) AS salida

            FROM public.solicitudes s

            JOIN public.servicios se

              ON se.solicitud_id = s.id

            JOIN public.servicio_viajeros sv

              ON sv.servicio_id = se.id

            JOIN public.solicitud_viajeros v

              ON v.id = sv.solicitud_viajero_id

            JOIN public.profiles p

              ON p.empleado_id = v.empleado_id

            WHERE s.estado = 'confirmada'

              AND se.tipo = 'vuelo'

              AND NOT se.cancelado

              AND private.empleado_elegible(
                  v.empleado_id
              )

              AND private.servicio_cubierto(
                  se.id
              )

        )

        SELECT *

        FROM vuelos

        WHERE salida > now()

          AND salida <=
              now() + interval '24 hours'

    LOOP

        INSERT INTO public.notificaciones (

            destinatario_id,
            solicitud_id,
            tipo,
            titulo,
            mensaje,
            clave_evento

        )

        VALUES (

            v_viaje.destinatario_id,

            v_viaje.solicitud_id,

            'viaje_proximo',

            'Tu proximo vuelo',

            'Tienes un vuelo en las proximas 24 horas. Consulta tu itinerario actualizado.',

            'viaje_proximo:' ||

                v_viaje.servicio_id::TEXT || ':' ||

                extract(
                    epoch FROM v_viaje.salida
                )::BIGINT::TEXT

        )

        ON CONFLICT (
            destinatario_id,
            clave_evento
        )

        DO NOTHING;

        GET DIAGNOSTICS
            v_insertados = ROW_COUNT;

        v_total :=
            v_total + v_insertados;

    END LOOP;

    RETURN v_total;

END;
$$;

-- =========================================
-- 8. SOLICITUDES URGENTES
-- =========================================

CREATE OR REPLACE FUNCTION
private.generar_alertas_urgentes()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud RECORD;

    v_destinatario RECORD;

    v_insertados INTEGER;

    v_total INTEGER := 0;

BEGIN

    FOR v_solicitud IN

        WITH pendientes AS (

            SELECT

                s.id,

                s.consecutivo,

                min(

                    CASE

                        WHEN se.hora_inicio IS NOT NULL

                         AND se.zona_horaria_inicio
                             IS NOT NULL

                        THEN

                            private.instante_salida_vuelo(

                                se.fecha_inicio,

                                se.hora_inicio,

                                se.zona_horaria_inicio

                            )

                        ELSE NULL

                    END

                ) AS salida,

                min(se.fecha_inicio)
                    AS fecha_salida

            FROM public.solicitudes s

            JOIN public.servicios se

              ON se.solicitud_id = s.id

            WHERE s.estado IN (

                'pendiente',
                'en_gestion'

            )

              AND se.tipo = 'vuelo'

              AND NOT se.cancelado

              AND NOT private.servicio_cubierto(
                  se.id
              )

            GROUP BY
                s.id,
                s.consecutivo

        )

        SELECT *

        FROM pendientes

        WHERE

            salida <=
                now() + interval '48 hours'

            OR (

                fecha_salida <=

                    timezone(
                        'America/Bogota',
                        now()
                    )::DATE + 2

            )

    LOOP

        FOR v_destinatario IN

            SELECT p.id

            FROM public.profiles p

            WHERE p.rol IN (

                'gestor',
                'administrador'

            )

              AND private.empleado_elegible(
                  p.empleado_id
              )

        LOOP

            INSERT INTO public.notificaciones (

                destinatario_id,
                solicitud_id,
                tipo,
                titulo,
                mensaje,
                clave_evento

            )

            VALUES (

                v_destinatario.id,

                v_solicitud.id,

                'solicitud_urgente',

                'Solicitud requiere atencion',

                'Hay vuelos pendientes de gestionar con fecha de salida proxima o vencida.',

                'solicitud_urgente:' ||

                    v_solicitud.id::TEXT || ':' ||

                    COALESCE(

                        v_solicitud.fecha_salida::TEXT,

                        'sin_fecha'

                    )

            )

            ON CONFLICT (
                destinatario_id,
                clave_evento
            )

            DO NOTHING;

            GET DIAGNOSTICS
                v_insertados = ROW_COUNT;

            v_total :=
                v_total + v_insertados;

        END LOOP;

    END LOOP;

    RETURN v_total;

END;
$$;

-- =========================================
-- 9. MOTOR CENTRAL DE ALERTAS
-- =========================================

CREATE OR REPLACE FUNCTION
private.ejecutar_motor_alertas()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_documentales INTEGER;

    v_viajes INTEGER;

    v_urgentes INTEGER;

BEGIN

    -- Impedir ejecuciones simultaneas
    -- del mismo motor.

    IF NOT pg_try_advisory_xact_lock(
        17002601::BIGINT
    ) THEN

        RETURN jsonb_build_object(
            'estado', 'ejecucion_en_curso'
        );

    END IF;

    v_documentales :=
        private.generar_alertas_documentales();

    v_viajes :=
        private.generar_alertas_viajes();

    v_urgentes :=
        private.generar_alertas_urgentes();

    RETURN jsonb_build_object(

        'estado', 'completado',

        'alertas_documentales',
            v_documentales,

        'alertas_viajes',
            v_viajes,

        'alertas_urgentes',
            v_urgentes,

        'total',

            v_documentales +

            v_viajes +

            v_urgentes

    );

END;
$$;

-- =========================================
-- 10. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION

    private.notificar_documento(

        UUID,
        UUID,
        public.tipo_notificacion,
        TEXT,
        TEXT,
        TEXT

    ),

    private.generar_alertas_documentales(),

    private.instante_salida_vuelo(
        DATE, TIME, TEXT
    ),

    private.generar_alertas_viajes(),

    private.generar_alertas_urgentes(),

    private.ejecutar_motor_alertas()

FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION

    public.listar_mis_notificaciones(

        BOOLEAN,
        public.tipo_notificacion,
        INTEGER,
        INTEGER

    ),

    public.contar_notificaciones_no_leidas()

FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION

    public.listar_mis_notificaciones(

        BOOLEAN,
        public.tipo_notificacion,
        INTEGER,
        INTEGER

    ),

    public.contar_notificaciones_no_leidas()

TO authenticated;

COMMIT;