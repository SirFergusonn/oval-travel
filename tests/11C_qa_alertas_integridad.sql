BEGIN;

-- =====================================================
-- OVAL TRAVEL
-- QA-11C: ALERTAS E INTEGRIDAD
-- Todas las operaciones se revierten al finalizar.
-- =====================================================

SELECT set_config('oval.qa.admin', id::text, true)
FROM auth.users
WHERE email = 'admin@oval-travel.example';

SELECT set_config('oval.qa.gestor', id::text, true)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

SELECT set_config('oval.qa.solicitante', id::text, true)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config('oval.qa.viajero_usuario', id::text, true)
FROM auth.users
WHERE email = 'consultor02@oval-travel.example';

SELECT set_config('oval.qa.suspendido', id::text, true)
FROM auth.users
WHERE email = 'consultor03@oval-travel.example';

SELECT set_config('oval.qa.empleado_viajero', id::text, true)
FROM public.empleados
WHERE correo = 'consultor02@oval-travel.example';

SELECT set_config('oval.qa.empleado_suspendido', id::text, true)
FROM public.empleados
WHERE correo = 'consultor03@oval-travel.example';

SELECT set_config('oval.qa.proyecto', id::text, true)
FROM public.proyectos
WHERE codigo = 'QA-001';

-- =====================================================
-- 1. PRECISION TEMPORAL
-- =====================================================

DO $$
DECLARE
    v_12 TIMESTAMP :=
        timezone('America/Bogota', now() + interval '12 hours');

    v_47 TIMESTAMP :=
        timezone('America/Bogota', now() + interval '47 hours');

    v_48 TIMESTAMP :=
        timezone('America/Bogota', now() + interval '48 hours');

    v_49 TIMESTAMP :=
        timezone('America/Bogota', now() + interval '49 hours');

    v_pasado TIMESTAMP :=
        timezone('America/Bogota', now() - interval '2 hours');

    v_hoy DATE :=
        timezone('America/Bogota', now())::DATE;
BEGIN

    IF private.vuelo_requiere_atencion(
        v_12::DATE,
        v_12::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'QA11C.01 FAIL: Vuelo a 12 horas';
    END IF;

    RAISE NOTICE 'QA11C.01 PASS';

    IF private.vuelo_requiere_atencion(
        v_47::DATE,
        v_47::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'QA11C.02 FAIL: Vuelo a 47 horas';
    END IF;

    RAISE NOTICE 'QA11C.02 PASS';

    IF private.vuelo_requiere_atencion(
        v_48::DATE,
        v_48::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'QA11C.03 FAIL: Limite de 48 horas';
    END IF;

    RAISE NOTICE 'QA11C.03 PASS';

    IF private.vuelo_requiere_atencion(
        v_49::DATE,
        v_49::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'QA11C.04 FAIL: Vuelo a 49 horas';
    END IF;

    RAISE NOTICE 'QA11C.04 PASS';

    IF private.vuelo_requiere_atencion(
        v_pasado::DATE,
        v_pasado::TIME,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'QA11C.05 FAIL: Vuelo vencido';
    END IF;

    RAISE NOTICE 'QA11C.05 PASS';

    IF private.vuelo_requiere_atencion(
        v_hoy + 2,
        NULL,
        'America/Bogota'
    ) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'QA11C.06 FAIL: Fecha sin hora';
    END IF;

    RAISE NOTICE 'QA11C.06 PASS';

    IF private.vuelo_requiere_atencion(
        v_hoy + 3,
        NULL,
        'America/Bogota'
    ) IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'QA11C.07 FAIL: Fecha futura sin hora';
    END IF;

    RAISE NOTICE 'QA11C.07 PASS';

    IF private.vuelo_requiere_atencion(
        NULL,
        NULL,
        'America/Bogota'
    ) IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'QA11C.08 FAIL: Fecha inexistente';
    END IF;

    RAISE NOTICE 'QA11C.08 PASS';

END;
$$;

-- =====================================================
-- 2. CREAR DOS SOLICITUDES SINTETICAS
-- Una con salida en 12 horas.
-- Otra con salida en 49 horas.
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.solicitante'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.solicitante'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_s public.solicitudes%ROWTYPE;

    v_empleado UUID :=
        current_setting('oval.qa.empleado_viajero')::UUID;

    v_servicio UUID;

    v_salida TIMESTAMP;
    v_llegada TIMESTAMP;

    v_viajeros JSONB;
    v_servicios JSONB;

    v_horas INTEGER;
BEGIN

    v_viajeros := jsonb_build_array(
        jsonb_build_object(
            'empleado_id', v_empleado
        )
    );

    FOREACH v_horas IN ARRAY ARRAY[12, 49]
    LOOP

        v_servicio := gen_random_uuid();

        v_salida := timezone(
            'America/Bogota',
            now() + make_interval(hours => v_horas)
        );

        v_llegada := v_salida + interval '1 hour';

        SELECT *
        INTO v_s
        FROM public.crear_borrador(
            gen_random_uuid(),
            current_setting('oval.qa.proyecto')::UUID,
            'solo_ida'
        );

        v_servicios := jsonb_build_array(
            jsonb_build_object(
                'id', v_servicio,
                'tipo', 'vuelo',
                'orden', 1,

                'ciudad_origen', 'Bogota',
                'ciudad_destino', 'Medellin',

                'pais_origen', 'Colombia',
                'pais_destino', 'Colombia',

                'aeropuerto_origen', 'BOG',
                'aeropuerto_destino', 'MDE',

                'fecha_inicio', v_salida::DATE,
                'fecha_fin', v_llegada::DATE,

                'hora_inicio', v_salida::TIME,
                'hora_fin', v_llegada::TIME,

                'zona_horaria_inicio', 'America/Bogota',
                'zona_horaria_fin', 'America/Bogota',

                'aerolinea', 'Avianca',
                'numero_vuelo', 'QA' || v_horas::TEXT,

                'viajeros', v_viajeros
            )
        );

        SELECT *
        INTO v_s
        FROM public.guardar_itinerario(
            v_s.id,
            v_s.version,
            v_viajeros,
            v_servicios
        );

        SELECT *
        INTO v_s
        FROM public.enviar_solicitud(
            v_s.id,
            v_s.version
        );

        IF v_s.estado IS DISTINCT FROM 'pendiente' THEN
            RAISE EXCEPTION
                'QA11C FAIL: Solicitud sintetica no enviada';
        END IF;

        IF v_horas = 12 THEN

            PERFORM set_config(
                'oval.qa.urgente', v_s.id::TEXT, true
            );

            PERFORM set_config(
                'oval.qa.urgente_version',
                v_s.version::TEXT,
                true
            );

            PERFORM set_config(
                'oval.qa.urgente_servicio',
                v_servicio::TEXT,
                true
            );

            RAISE NOTICE 'QA11C.09 PASS';

        ELSE

            PERFORM set_config(
                'oval.qa.no_urgente', v_s.id::TEXT, true
            );

            RAISE NOTICE 'QA11C.10 PASS';

        END IF;

    END LOOP;

END;
$$;

RESET ROLE;

SELECT set_config(
    'oval.qa.viajero_id',
    id::TEXT,
    true
)
FROM public.solicitud_viajeros
WHERE solicitud_id =
    current_setting('oval.qa.urgente')::UUID
AND empleado_id =
    current_setting('oval.qa.empleado_viajero')::UUID;

-- =====================================================
-- 3. EJECUTAR MOTOR DE ALERTAS URGENTES
-- =====================================================

DO $$
DECLARE
    v_urgente UUID :=
        current_setting('oval.qa.urgente')::UUID;

    v_no_urgente UUID :=
        current_setting('oval.qa.no_urgente')::UUID;

    v_antes BIGINT;
    v_despues BIGINT;
BEGIN

    PERFORM private.generar_alertas_urgentes();

    IF NOT EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE solicitud_id = v_urgente
          AND tipo::TEXT = 'solicitud_urgente'
    ) THEN
        RAISE EXCEPTION
            'QA11C.11 FAIL: Alerta urgente no generada';
    END IF;

    RAISE NOTICE 'QA11C.11 PASS';

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE solicitud_id = v_no_urgente
          AND tipo::TEXT = 'solicitud_urgente'
    ) THEN
        RAISE EXCEPTION
            'QA11C.12 FAIL: Falso positivo a 49 horas';
    END IF;

    RAISE NOTICE 'QA11C.12 PASS';

    SELECT count(*)
    INTO v_antes
    FROM public.notificaciones
    WHERE solicitud_id = v_urgente
      AND tipo::TEXT = 'solicitud_urgente';

    PERFORM private.generar_alertas_urgentes();

    SELECT count(*)
    INTO v_despues
    FROM public.notificaciones
    WHERE solicitud_id = v_urgente
      AND tipo::TEXT = 'solicitud_urgente';

    IF v_antes IS DISTINCT FROM v_despues THEN
        RAISE EXCEPTION
            'QA11C.13 FAIL: Alertas urgentes duplicadas';
    END IF;

    RAISE NOTICE 'QA11C.13 PASS';

END;
$$;

-- =====================================================
-- 4. VISIBILIDAD DE ALERTAS URGENTES
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.gestor'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.gestor'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE solicitud_id =
            current_setting('oval.qa.urgente')::UUID
          AND tipo::TEXT = 'solicitud_urgente'
    ) THEN
        RAISE EXCEPTION
            'QA11C.14 FAIL: Gestor sin alerta urgente';
    END IF;

    RAISE NOTICE 'QA11C.14 PASS';

END;
$$;

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.solicitante'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.solicitante'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE solicitud_id =
            current_setting('oval.qa.urgente')::UUID
          AND tipo::TEXT = 'solicitud_urgente'
    ) THEN
        RAISE EXCEPTION
            'QA11C.15 FAIL: Alerta administrativa expuesta';
    END IF;

    RAISE NOTICE 'QA11C.15 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 5. CONFIRMAR EL VUELO URGENTE
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.gestor'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.gestor'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.urgente')::UUID;

    v_s public.solicitudes%ROWTYPE;
    v_r JSONB;
BEGIN

    SELECT *
    INTO v_s
    FROM public.tomar_solicitud(
        v_id,
        current_setting('oval.qa.urgente_version')::BIGINT
    );

    IF v_s.estado IS DISTINCT FROM 'en_gestion' THEN
        RAISE EXCEPTION
            'QA11C.16 FAIL: Gestion no iniciada';
    END IF;

    RAISE NOTICE 'QA11C.16 PASS';

    v_r := public.registrar_reserva(
        v_id,
        v_s.version,
        gen_random_uuid(),
        'vuelo',
        'Avianca',
        'QA11C-PNR',
        timezone('America/Bogota', now())::DATE,
        FALSE,
        NULL,
        'Reserva sintetica QA11C',
        450000,
        jsonb_build_array(
            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.urgente_servicio')::UUID,
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_id')::UUID,
                'asiento_asignado', '15A'
            )
        )
    );

    IF v_r->>'estado' IS DISTINCT FROM 'confirmada' THEN
        RAISE EXCEPTION
            'QA11C.17 FAIL: Vuelo no confirmado';
    END IF;

    RAISE NOTICE 'QA11C.17 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 6. ALERTAS DESPUES DE LA CONFIRMACION
-- =====================================================

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.urgente')::UUID;

    v_antes BIGINT;
    v_despues BIGINT;

    v_ids_anteriores JSONB;
    v_ids_nuevos JSONB;
BEGIN

    SELECT count(*)
    INTO v_antes
    FROM public.notificaciones
    WHERE solicitud_id = v_id
      AND tipo::TEXT = 'solicitud_urgente';

    PERFORM private.generar_alertas_urgentes();

    SELECT count(*)
    INTO v_despues
    FROM public.notificaciones
    WHERE solicitud_id = v_id
      AND tipo::TEXT = 'solicitud_urgente';

    IF v_antes IS DISTINCT FROM v_despues THEN
        RAISE EXCEPTION
            'QA11C.18 FAIL: Nueva alerta urgente tras confirmacion';
    END IF;

    RAISE NOTICE 'QA11C.18 PASS';

    -- Guardar las notificaciones existentes antes
    -- de ejecutar el motor de recordatorios.

    SELECT COALESCE(
        jsonb_agg(n.id),
        '[]'::JSONB
    )
    INTO v_ids_anteriores
    FROM public.notificaciones n
    WHERE solicitud_id = v_id;

    PERFORM private.generar_alertas_viajes();

    SELECT COALESCE(
        jsonb_agg(n.id),
        '[]'::JSONB
    )
    INTO v_ids_nuevos
    FROM public.notificaciones n
    WHERE solicitud_id = v_id
      AND NOT (
          v_ids_anteriores ? n.id::TEXT
      );

    IF jsonb_array_length(v_ids_nuevos)
        IS DISTINCT FROM 1
    THEN
        RAISE EXCEPTION
            'QA11C.19 FAIL: Recordatorios generados: %',
            jsonb_array_length(v_ids_nuevos);
    END IF;

    PERFORM set_config(
        'oval.qa.recordatorios',
        v_ids_nuevos::TEXT,
        true
    );

    RAISE NOTICE 'QA11C.19 PASS';

    SELECT count(*)
    INTO v_antes
    FROM public.notificaciones
    WHERE solicitud_id = v_id;

    PERFORM private.generar_alertas_viajes();

    SELECT count(*)
    INTO v_despues
    FROM public.notificaciones
    WHERE solicitud_id = v_id;

    IF v_antes IS DISTINCT FROM v_despues THEN
        RAISE EXCEPTION
            'QA11C.20 FAIL: Recordatorios duplicados';
    END IF;

    RAISE NOTICE 'QA11C.20 PASS';

END;
$$;

-- =====================================================
-- 7. PRIVACIDAD DEL RECORDATORIO DE VIAJE
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.viajero_usuario'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.viajero_usuario'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM public.notificaciones n
        WHERE current_setting(
            'oval.qa.recordatorios'
        )::JSONB ? n.id::TEXT
    ) THEN
        RAISE EXCEPTION
            'QA11C.21 FAIL: Viajero sin recordatorio';
    END IF;

    RAISE NOTICE 'QA11C.21 PASS';

END;
$$;

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.solicitante'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.solicitante'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones n
        WHERE current_setting(
            'oval.qa.recordatorios'
        )::JSONB ? n.id::TEXT
    ) THEN
        RAISE EXCEPTION
            'QA11C.22 FAIL: Recordatorio visible al no viajero';
    END IF;

    RAISE NOTICE 'QA11C.22 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 8. SUSPENDER CUENTA SINTETICA
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.admin'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.admin'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    PERFORM public.actualizar_estado_cuenta(
        current_setting('oval.qa.suspendido')::UUID,
        FALSE,
        'Suspension sintetica QA11C'
    );

END;
$$;

RESET ROLE;

DO $$
BEGIN

    IF (
        SELECT activo
        FROM public.profiles
        WHERE id =
            current_setting('oval.qa.suspendido')::UUID
    ) IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION
            'QA11C.23 FAIL: Cuenta no suspendida';
    END IF;

    RAISE NOTICE 'QA11C.23 PASS';

    IF (
        SELECT activo
        FROM public.empleados
        WHERE id =
            current_setting('oval.qa.empleado_suspendido')::UUID
    ) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION
            'QA11C.24 FAIL: Empleado desactivado indebidamente';
    END IF;

    RAISE NOTICE 'QA11C.24 PASS';

END;
$$;

-- =====================================================
-- 9. IMPORTAR MAESTRO DE COLABORADORES
-- La importacion no debe reactivar la cuenta.
-- =====================================================

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_registros JSONB;

    v_previsualizacion JSONB;
    v_resultado JSONB;
BEGIN

    v_registros := jsonb_build_array(
        jsonb_build_object(
            'nombre', 'Consultor QA 03 Actualizado',
            'correo', 'consultor03@oval-travel.example'
        )
    );

    v_previsualizacion :=
        public.previsualizar_importacion_colaboradores(
            v_registros
        );

    IF v_previsualizacion->>'valida'
        IS DISTINCT FROM 'true'
    THEN
        RAISE EXCEPTION
            'QA11C.25 FAIL: Importacion invalida: %',
            v_previsualizacion;
    END IF;

    RAISE NOTICE 'QA11C.25 PASS';

    v_resultado :=
        public.aplicar_importacion_colaboradores(
            v_registros,
            'QA11C_colaboradores.xlsx',
            gen_random_uuid(),
            v_previsualizacion->>'huella_validacion',
            FALSE
        );

    IF NULLIF(
        v_resultado->>'importacion_id',
        ''
    ) IS NULL THEN
        RAISE EXCEPTION
            'QA11C.26 FAIL: Importacion no aplicada';
    END IF;

    RAISE NOTICE 'QA11C.26 PASS';

END;
$$;

RESET ROLE;

DO $$
BEGIN

    IF (
        SELECT activo
        FROM public.profiles
        WHERE id =
            current_setting('oval.qa.suspendido')::UUID
    ) IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION
            'QA11C.27 FAIL: Importacion reactivo cuenta suspendida';
    END IF;

    RAISE NOTICE 'QA11C.27 PASS';

    IF NOT EXISTS (
        SELECT 1
        FROM public.empleados
        WHERE id =
            current_setting('oval.qa.empleado_suspendido')::UUID
          AND activo = TRUE
          AND nombre = 'Consultor QA 03 Actualizado'
    ) THEN
        RAISE EXCEPTION
            'QA11C.28 FAIL: Maestro no actualizado';
    END IF;

    RAISE NOTICE 'QA11C.28 PASS';

END;
$$;

-- =====================================================
-- 10. COMPROBAR BLOQUEO OPERATIVO REAL
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.suspendido'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.suspendido'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_rechazado BOOLEAN := FALSE;
BEGIN

    BEGIN

        PERFORM public.crear_borrador(
            gen_random_uuid(),
            current_setting('oval.qa.proyecto')::UUID,
            'solo_ida'
        );

    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA11C.29 FAIL: Cuenta suspendida puede operar';
    END IF;

    RAISE NOTICE 'QA11C.29 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 11. REACTIVACION AUTORIZADA
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.admin'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.admin'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    PERFORM public.actualizar_estado_cuenta(
        current_setting('oval.qa.suspendido')::UUID,
        TRUE,
        'Reactivacion sintetica QA11C'
    );

END;
$$;

RESET ROLE;

DO $$
BEGIN

    IF (
        SELECT activo
        FROM public.profiles
        WHERE id =
            current_setting('oval.qa.suspendido')::UUID
    ) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION
            'QA11C.30 FAIL: Reactivacion incorrecta';
    END IF;

    RAISE NOTICE 'QA11C.30 PASS';

END;
$$;

-- =====================================================
-- 12. COMPROBAR RECUPERACION DE ACCESO
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.suspendido'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.suspendido'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_s public.solicitudes%ROWTYPE;
BEGIN

    SELECT *
    INTO v_s
    FROM public.crear_borrador(
        gen_random_uuid(),
        current_setting('oval.qa.proyecto')::UUID,
        'solo_ida'
    );

    IF v_s.id IS NULL
    OR v_s.estado IS DISTINCT FROM 'borrador'
    THEN
        RAISE EXCEPTION
            'QA11C.31 FAIL: Acceso no recuperado';
    END IF;

    RAISE NOTICE 'QA11C.31 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 13. SEGURIDAD DEL MOTOR AUTOMATICO
-- =====================================================

DO $$
BEGIN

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
            'QA11C.32 FAIL: Motor urgente expuesto';
    END IF;

    RAISE NOTICE 'QA11C.32 PASS';

    IF has_function_privilege(
        'authenticated',
        'private.generar_alertas_viajes()',
        'EXECUTE'
    )
    OR has_function_privilege(
        'anon',
        'private.generar_alertas_viajes()',
        'EXECUTE'
    ) THEN
        RAISE EXCEPTION
            'QA11C.33 FAIL: Motor de viajes expuesto';
    END IF;

    RAISE NOTICE 'QA11C.33 PASS';

    IF has_function_privilege(
        'authenticated',
        'private.ejecutar_motor_alertas()',
        'EXECUTE'
    )
    OR has_function_privilege(
        'anon',
        'private.ejecutar_motor_alertas()',
        'EXECUTE'
    ) THEN
        RAISE EXCEPTION
            'QA11C.34 FAIL: Motor general expuesto';
    END IF;

    RAISE NOTICE 'QA11C.34 PASS';

    IF NOT EXISTS (
        SELECT 1
        FROM cron.job
        WHERE active = TRUE
          AND schedule = '*/30 * * * *'
          AND command ILIKE
              '%private.ejecutar_motor_alertas()%'
    ) THEN
        RAISE EXCEPTION
            'QA11C.35 FAIL: Automatizacion no activa';
    END IF;

    RAISE NOTICE 'QA11C.35 PASS';

END;
$$;

-- =====================================================
-- 14. RESULTADO FINAL
-- =====================================================

SELECT
    'QA-11C' AS bloque,
    'PASS' AS resultado,
    35 AS comprobaciones_superadas,
    'Alertas, recordatorios e integridad de cuentas'
        AS descripcion;

ROLLBACK;