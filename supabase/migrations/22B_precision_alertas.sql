BEGIN;

-- OVAL TRAVEL
-- 22B - Precision temporal de alertas operativas.
-- Conserva firmas, destinatarios e idempotencia.

-- =========================================
-- 1. FUNCION DE EVALUACION TEMPORAL
-- =========================================

CREATE OR REPLACE FUNCTION
private.vuelo_requiere_atencion(
    p_fecha DATE,
    p_hora TIME WITHOUT TIME ZONE,
    p_zona TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SET search_path TO ''
AS $function$

    SELECT CASE

        WHEN p_fecha IS NULL
        THEN FALSE

        -- Si existe una salida exacta valida,
        -- aplicar el umbral real de 48 horas.

        WHEN private.instante_salida_vuelo(
            p_fecha,
            p_hora,
            p_zona
        ) IS NOT NULL

        THEN private.instante_salida_vuelo(
            p_fecha,
            p_hora,
            p_zona
        ) <= now() + interval '48 hours'

        -- Si no existe una hora exacta valida,
        -- conservar el criterio preventivo por fecha.

        ELSE p_fecha <=
            timezone(
                'America/Bogota',
                now()
            )::DATE + 2

    END;

$function$;

REVOKE ALL ON FUNCTION
    private.vuelo_requiere_atencion(
        DATE,
        TIME WITHOUT TIME ZONE,
        TEXT
    )
FROM PUBLIC, anon, authenticated;

-- =========================================
-- 2. GENERADOR DE ALERTAS URGENTES
-- =========================================

CREATE OR REPLACE FUNCTION
private.generar_alertas_urgentes()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$

DECLARE

    v_solicitud RECORD;

    v_destinatario RECORD;

    v_insertados INTEGER;

    v_total INTEGER := 0;

BEGIN

    FOR v_solicitud IN

        WITH vuelos_pendientes AS (

            SELECT

                s.id,

                s.consecutivo,

                se.fecha_inicio,

                private.vuelo_requiere_atencion(
                    se.fecha_inicio,
                    se.hora_inicio,
                    se.zona_horaria_inicio
                ) AS requiere_atencion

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

        )

        SELECT

            id,

            consecutivo,

            min(fecha_inicio)
                AS fecha_salida

        FROM vuelos_pendientes

        GROUP BY
            id,
            consecutivo

        HAVING bool_or(requiere_atencion)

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

$function$;

REVOKE ALL ON FUNCTION
    private.generar_alertas_urgentes()
FROM PUBLIC, anon, authenticated;

-- =========================================
-- 3. PRUEBAS TEMPORALES AUTOMATICAS
-- =========================================

DO $$
DECLARE

    v_ahora TIMESTAMP WITHOUT TIME ZONE :=
        timezone('America/Bogota', now());

    v_salida TIMESTAMP WITHOUT TIME ZONE;

    v_hoy DATE :=
        timezone('America/Bogota', now())::DATE;

BEGIN

    -- 22B.01: Vuelo dentro de 12 horas.

    v_salida := v_ahora + interval '12 hours';

    IF private.vuelo_requiere_atencion(
        v_salida::DATE,
        v_salida::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN

        RAISE EXCEPTION
            '22B.01 FAIL: Vuelo en 12 horas';

    END IF;

    -- 22B.02: Vuelo dentro de 47 horas.

    v_salida := v_ahora + interval '47 hours';

    IF private.vuelo_requiere_atencion(
        v_salida::DATE,
        v_salida::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN

        RAISE EXCEPTION
            '22B.02 FAIL: Vuelo en 47 horas';

    END IF;

    -- 22B.03: Limite exacto de 48 horas.

    v_salida := v_ahora + interval '48 hours';

    IF private.vuelo_requiere_atencion(
        v_salida::DATE,
        v_salida::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN

        RAISE EXCEPTION
            '22B.03 FAIL: Limite de 48 horas';

    END IF;

    -- 22B.04: Vuelo dentro de 49 horas.

    v_salida := v_ahora + interval '49 hours';

    IF private.vuelo_requiere_atencion(
        v_salida::DATE,
        v_salida::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM FALSE THEN

        RAISE EXCEPTION
            '22B.04 FAIL: Alerta anticipada';

    END IF;

    -- 22B.05: Vuelo dentro de 7 dias.

    v_salida := v_ahora + interval '7 days';

    IF private.vuelo_requiere_atencion(
        v_salida::DATE,
        v_salida::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM FALSE THEN

        RAISE EXCEPTION
            '22B.05 FAIL: Vuelo futuro';

    END IF;

    -- 22B.06: Vuelo vencido sin gestionar.

    v_salida := v_ahora - interval '2 hours';

    IF private.vuelo_requiere_atencion(
        v_salida::DATE,
        v_salida::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN

        RAISE EXCEPTION
            '22B.06 FAIL: Vuelo vencido';

    END IF;

    -- 22B.07: Vuelo manana sin hora.

    IF private.vuelo_requiere_atencion(
        v_hoy + 1,
        NULL,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN

        RAISE EXCEPTION
            '22B.07 FAIL: Fecha proxima sin hora';

    END IF;

    -- 22B.08: Limite preventivo por fecha.

    IF private.vuelo_requiere_atencion(
        v_hoy + 2,
        NULL,
        NULL
    ) IS DISTINCT FROM TRUE THEN

        RAISE EXCEPTION
            '22B.08 FAIL: Limite por fecha';

    END IF;

    -- 22B.09: Fecha fuera del limite.

    IF private.vuelo_requiere_atencion(
        v_hoy + 3,
        NULL,
        NULL
    ) IS DISTINCT FROM FALSE THEN

        RAISE EXCEPTION
            '22B.09 FAIL: Fecha fuera del limite';

    END IF;

    -- 22B.10: Fecha inexistente.

    IF private.vuelo_requiere_atencion(
        NULL,
        NULL,
        NULL
    ) IS DISTINCT FROM FALSE THEN

        RAISE EXCEPTION
            '22B.10 FAIL: Fecha inexistente';

    END IF;

    -- 22B.11: Zona horaria invalida.
    -- Aplicar criterio preventivo por fecha.

    IF private.vuelo_requiere_atencion(
        v_hoy + 1,
        TIME '10:00:00',
        'Zona/Inexistente'
    ) IS DISTINCT FROM TRUE THEN

        RAISE EXCEPTION
            '22B.11 FAIL: Zona horaria invalida';

    END IF;

    -- 22B.12: Conversion de otra zona horaria.

    v_salida := timezone(
        'America/New_York',
        now() + interval '24 hours'
    );

    IF private.vuelo_requiere_atencion(
        v_salida::DATE,
        v_salida::TIME,
        'America/New_York'
    ) IS DISTINCT FROM TRUE THEN

        RAISE EXCEPTION
            '22B.12 FAIL: Zona horaria internacional';

    END IF;

    RAISE NOTICE
        '22B.01 a 22B.12 PASS';

END;
$$;

-- =========================================
-- 4. VERIFICACION DE SEGURIDAD
-- =========================================

DO $$
BEGIN

    -- 22B.13: Funcion auxiliar privada.

    IF has_function_privilege(
        'authenticated',
        'private.vuelo_requiere_atencion(date,time without time zone,text)',
        'EXECUTE'
    )

    OR has_function_privilege(
        'anon',
        'private.vuelo_requiere_atencion(date,time without time zone,text)',
        'EXECUTE'
    ) THEN

        RAISE EXCEPTION
            '22B.13 FAIL: Funcion auxiliar expuesta';

    END IF;

    -- 22B.14: Generador privado.

    IF has_function_privilege(
        'authenticated',
        'private.generar_alertas_urgentes()',
        'EXECUTE'
    )

    OR has_function_privilege(
        'anon',
        'private.generar_alertas_urgentes()',
        'EXECUTE'
    ) THEN

        RAISE EXCEPTION
            '22B.14 FAIL: Generador expuesto';

    END IF;

    -- 22B.15: Automatizacion conservada.

    IF NOT EXISTS (

        SELECT 1

        FROM cron.job

        WHERE jobname = 'oval-travel-alertas'

          AND active

          AND schedule = '*/30 * * * *'

          AND command ILIKE
              '%private.ejecutar_motor_alertas()%'

    ) THEN

        RAISE EXCEPTION
            '22B.15 FAIL: Automatizacion alterada';

    END IF;

    RAISE NOTICE
        '22B.13 a 22B.15 PASS';

END;
$$;

COMMIT;

-- =========================================
-- 5. RESULTADO FINAL
-- =========================================

SELECT

    '22B' AS migracion,

    'PASS' AS resultado,

    15 AS comprobaciones_superadas,

    'Precision temporal de alertas operativas'
        AS descripcion;