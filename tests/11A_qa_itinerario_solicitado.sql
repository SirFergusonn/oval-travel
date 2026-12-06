BEGIN;

-- OVAL TRAVEL
-- QA-11A: Conservacion del itinerario solicitado.
-- Todas las operaciones de prueba se revierten.

SELECT set_config('oval.qa.consultor', id::text, true)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config('oval.qa.otro', id::text, true)
FROM auth.users
WHERE email = 'consultor02@oval-travel.example';

SELECT set_config('oval.qa.gestor', id::text, true)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

SELECT set_config('oval.qa.empleado', id::text, true)
FROM public.empleados
WHERE correo = 'consultor01@oval-travel.example';

SELECT set_config('oval.qa.proyecto', id::text, true)
FROM public.proyectos
WHERE codigo = 'QA-001';

-- =========================================
-- 1. CREAR Y ENVIAR SOLICITUD
-- =========================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.consultor'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.consultor'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_s public.solicitudes%ROWTYPE;
    v_empleado UUID :=
        current_setting('oval.qa.empleado')::UUID;
    v_proyecto UUID :=
        current_setting('oval.qa.proyecto')::UUID;
    v_servicio UUID := gen_random_uuid();
    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE + 30;
    v_viajeros JSONB;
    v_servicios JSONB;
BEGIN

    SELECT *
    INTO v_s
    FROM public.crear_borrador(
        gen_random_uuid(),
        v_proyecto,
        'solo_ida'
    );

    v_viajeros := jsonb_build_array(
        jsonb_build_object(
            'empleado_id', v_empleado
        )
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
            'fecha_inicio', v_fecha,
            'fecha_fin', v_fecha,
            'hora_inicio', '08:00:00',
            'hora_fin', '09:00:00',
            'zona_horaria_inicio', 'America/Bogota',
            'zona_horaria_fin', 'America/Bogota',
            'aerolinea', 'Avianca',
            'numero_vuelo', 'QA110',
            'viajeros', jsonb_build_array(
                jsonb_build_object(
                    'empleado_id', v_empleado,
                    'equipaje_mochila', true,
                    'equipaje_10kg', false,
                    'equipaje_15kg', false,
                    'equipaje_23kg', true,
                    'preferencia_asiento', 'ventana'
                )
            )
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
            'QA11A.01 FAIL: Envio incorrecto';
    END IF;

    PERFORM set_config(
        'oval.qa.solicitud', v_s.id::text, true
    );

    PERFORM set_config(
        'oval.qa.version', v_s.version::text, true
    );

    PERFORM set_config(
        'oval.qa.servicio', v_servicio::text, true
    );

    PERFORM set_config(
        'oval.qa.viajeros', v_viajeros::text, true
    );

    PERFORM set_config(
        'oval.qa.servicios', v_servicios::text, true
    );

    RAISE NOTICE 'QA11A.01 PASS';

END;
$$;

RESET ROLE;

-- =========================================
-- 2. VALIDAR SNAPSHOT INICIAL
-- =========================================

DO $$
DECLARE
    v_i private.itinerarios_solicitados%ROWTYPE;
BEGIN

    SELECT *
    INTO v_i
    FROM private.itinerarios_solicitados
    WHERE solicitud_id =
        current_setting('oval.qa.solicitud')::UUID;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'QA11A.02 FAIL: Snapshot inexistente';
    END IF;

    RAISE NOTICE 'QA11A.02 PASS';

    IF jsonb_array_length(v_i.viajeros) <> 1
    OR jsonb_array_length(v_i.servicios) <> 1
    OR jsonb_array_length(v_i.asignaciones) <> 1
    THEN
        RAISE EXCEPTION
            'QA11A.03 FAIL: Snapshot incompleto';
    END IF;

    RAISE NOTICE 'QA11A.03 PASS';

    IF v_i.servicios->0->>'aerolinea'
        IS DISTINCT FROM 'Avianca'
    OR v_i.asignaciones->0->>'preferencia_asiento'
        IS DISTINCT FROM 'ventana'
    OR v_i.asignaciones->0->>'equipaje_23kg'
        IS DISTINCT FROM 'true'
    THEN
        RAISE EXCEPTION
            'QA11A.04 FAIL: Preferencias incorrectas';
    END IF;

    RAISE NOTICE 'QA11A.04 PASS';

    IF v_i.version IS DISTINCT FROM
        current_setting('oval.qa.version')::BIGINT
    THEN
        RAISE EXCEPTION
            'QA11A.05 FAIL: Version incorrecta';
    END IF;

    RAISE NOTICE 'QA11A.05 PASS';

END;
$$;

-- =========================================
-- 3. EDITAR SOLICITUD PENDIENTE
-- =========================================

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_s public.solicitudes%ROWTYPE;
    v_servicios JSONB :=
        current_setting('oval.qa.servicios')::JSONB;
    v_viajeros JSONB :=
        current_setting('oval.qa.viajeros')::JSONB;
BEGIN

    v_servicios := jsonb_set(
        v_servicios,
        '{0,aerolinea}',
        '"LATAM"'::JSONB
    );

    v_servicios := jsonb_set(
        v_servicios,
        '{0,viajeros,0,preferencia_asiento}',
        '"pasillo"'::JSONB
    );

    SELECT *
    INTO v_s
    FROM public.editar_solicitud_pendiente(
        current_setting('oval.qa.solicitud')::UUID,
        current_setting('oval.qa.version')::BIGINT,
        current_setting('oval.qa.proyecto')::UUID,
        'solo_ida',
        'Edicion sintetica QA',
        v_viajeros,
        v_servicios
    );

    IF v_s.estado IS DISTINCT FROM 'pendiente' THEN
        RAISE EXCEPTION
            'QA11A.06 FAIL: Edicion incorrecta';
    END IF;

    PERFORM set_config(
        'oval.qa.version', v_s.version::text, true
    );

    RAISE NOTICE 'QA11A.06 PASS';

END;
$$;

RESET ROLE;

DO $$
DECLARE
    v_i private.itinerarios_solicitados%ROWTYPE;
BEGIN

    SELECT *
    INTO v_i
    FROM private.itinerarios_solicitados
    WHERE solicitud_id =
        current_setting('oval.qa.solicitud')::UUID;

    IF v_i.servicios->0->>'aerolinea'
        IS DISTINCT FROM 'LATAM'
    OR v_i.asignaciones->0->>'preferencia_asiento'
        IS DISTINCT FROM 'pasillo'
    THEN
        RAISE EXCEPTION
            'QA11A.07 FAIL: Snapshot no actualizado';
    END IF;

    RAISE NOTICE 'QA11A.07 PASS';

    IF v_i.version IS DISTINCT FROM
        current_setting('oval.qa.version')::BIGINT
    THEN
        RAISE EXCEPTION
            'QA11A.08 FAIL: Version no actualizada';
    END IF;

    PERFORM set_config(
        'oval.qa.snapshot',
        to_jsonb(v_i)::text,
        true
    );

    RAISE NOTICE 'QA11A.08 PASS';

END;
$$;

-- =========================================
-- 4. INICIAR GESTION
-- =========================================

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
    v_s public.solicitudes%ROWTYPE;
BEGIN

    SELECT *
    INTO v_s
    FROM public.tomar_solicitud(
        current_setting('oval.qa.solicitud')::UUID,
        current_setting('oval.qa.version')::BIGINT
    );

    IF v_s.estado IS DISTINCT FROM 'en_gestion' THEN
        RAISE EXCEPTION
            'QA11A.09 FAIL: Gestion no iniciada';
    END IF;

    PERFORM set_config(
        'oval.qa.version', v_s.version::text, true
    );

    RAISE NOTICE 'QA11A.09 PASS';

END;
$$;

RESET ROLE;

-- =========================================
-- 5. SIMULAR ITINERARIO DEFINITIVO
-- =========================================

-- Modificacion privilegiada de datos sinteticos.
-- Permite aislar la prueba de conservacion del
-- snapshot sin depender de otra RPC administrativa.

UPDATE public.servicios
SET
    aerolinea = 'Wingo',
    numero_vuelo = 'QA999',
    hora_inicio = TIME '14:00:00',
    hora_fin = TIME '15:00:00'
WHERE id =
    current_setting('oval.qa.servicio')::UUID;

DO $$
DECLARE
    v_snapshot JSONB;
    v_rechazado BOOLEAN := FALSE;
BEGIN

    SELECT to_jsonb(i)
    INTO v_snapshot
    FROM private.itinerarios_solicitados i
    WHERE solicitud_id =
        current_setting('oval.qa.solicitud')::UUID;

    IF v_snapshot IS DISTINCT FROM
        current_setting('oval.qa.snapshot')::JSONB
    THEN
        RAISE EXCEPTION
            'QA11A.10 FAIL: Snapshot alterado durante gestion';
    END IF;

    RAISE NOTICE 'QA11A.10 PASS';

    BEGIN

        PERFORM private.capturar_itinerario_solicitado(
            current_setting('oval.qa.solicitud')::UUID
        );

    EXCEPTION
        WHEN SQLSTATE 'P0001' THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA11A.11 FAIL: Captura permitida durante gestion';
    END IF;

    RAISE NOTICE 'QA11A.11 PASS';

END;
$$;

-- =========================================
-- 6. DUPLICAR SOLICITUD
-- =========================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.consultor'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.consultor'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_nueva public.solicitudes%ROWTYPE;
    v_reintento public.solicitudes%ROWTYPE;
    v_clave UUID := gen_random_uuid();
BEGIN

    SELECT *
    INTO v_nueva
    FROM public.duplicar_solicitud(
        current_setting('oval.qa.solicitud')::UUID,
        v_clave
    );

    IF v_nueva.estado IS DISTINCT FROM 'borrador'
    OR v_nueva.id =
        current_setting('oval.qa.solicitud')::UUID
    OR v_nueva.duplicada_de IS DISTINCT FROM
        current_setting('oval.qa.solicitud')::UUID
    THEN
        RAISE EXCEPTION
            'QA11A.12 FAIL: Duplicacion incorrecta';
    END IF;

    RAISE NOTICE 'QA11A.12 PASS';

    SELECT *
    INTO v_reintento
    FROM public.duplicar_solicitud(
        current_setting('oval.qa.solicitud')::UUID,
        v_clave
    );

    IF v_reintento.id IS DISTINCT FROM v_nueva.id THEN
        RAISE EXCEPTION
            'QA11A.13 FAIL: Duplicacion no idempotente';
    END IF;

    PERFORM set_config(
        'oval.qa.duplicada', v_nueva.id::text, true
    );

    RAISE NOTICE 'QA11A.13 PASS';

END;
$$;

RESET ROLE;

-- =========================================
-- 7. VALIDAR CONTENIDO DUPLICADO
-- =========================================

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.duplicada')::UUID;
    v_se public.servicios%ROWTYPE;
    v_sv public.servicio_viajeros%ROWTYPE;
    v_s public.solicitudes%ROWTYPE;
BEGIN

    SELECT *
    INTO v_se
    FROM public.servicios
    WHERE solicitud_id = v_id;

    IF NOT FOUND OR (
        SELECT count(*)
        FROM public.servicios
        WHERE solicitud_id = v_id
    ) <> 1 THEN
        RAISE EXCEPTION
            'QA11A.14 FAIL: Servicios duplicados incorrectos';
    END IF;

    RAISE NOTICE 'QA11A.14 PASS';

    IF v_se.aerolinea IS DISTINCT FROM 'LATAM'
    OR v_se.ciudad_origen IS DISTINCT FROM 'Bogota'
    OR v_se.ciudad_destino IS DISTINCT FROM 'Medellin'
    THEN
        RAISE EXCEPTION
            'QA11A.15 FAIL: No recupera itinerario solicitado';
    END IF;

    RAISE NOTICE 'QA11A.15 PASS';

    IF v_se.fecha_inicio IS NOT NULL
    OR v_se.fecha_fin IS NOT NULL
    OR v_se.hora_inicio IS NOT NULL
    OR v_se.hora_fin IS NOT NULL
    OR v_se.numero_vuelo IS NOT NULL
    THEN
        RAISE EXCEPTION
            'QA11A.16 FAIL: Datos temporales no limpiados';
    END IF;

    RAISE NOTICE 'QA11A.16 PASS';

    SELECT *
    INTO v_sv
    FROM public.servicio_viajeros
    WHERE solicitud_id = v_id
      AND servicio_id = v_se.id;

    IF NOT FOUND
    OR v_sv.preferencia_asiento IS DISTINCT FROM 'pasillo'
    OR v_sv.equipaje_23kg IS DISTINCT FROM TRUE
    OR v_sv.equipaje_mochila IS DISTINCT FROM TRUE
    OR v_sv.asiento_asignado IS NOT NULL
    THEN
        RAISE EXCEPTION
            'QA11A.17 FAIL: Preferencias no conservadas';
    END IF;

    RAISE NOTICE 'QA11A.17 PASS';

    IF (
        SELECT count(*)
        FROM public.solicitud_viajeros
        WHERE solicitud_id = v_id
          AND empleado_id =
              current_setting('oval.qa.empleado')::UUID
    ) <> 1
    OR v_se.id =
        current_setting('oval.qa.servicio')::UUID
    THEN
        RAISE EXCEPTION
            'QA11A.18 FAIL: Viajeros o identificadores incorrectos';
    END IF;

    RAISE NOTICE 'QA11A.18 PASS';

    IF EXISTS (
        SELECT 1
        FROM public.reservas
        WHERE solicitud_id = v_id
    )
    OR EXISTS (
        SELECT 1
        FROM private.itinerarios_solicitados
        WHERE solicitud_id = v_id
    )
    THEN
        RAISE EXCEPTION
            'QA11A.19 FAIL: Datos operativos copiados';
    END IF;

    RAISE NOTICE 'QA11A.19 PASS';

    SELECT *
    INTO v_s
    FROM public.solicitudes
    WHERE id = v_id;

    IF v_s.proyecto_id IS DISTINCT FROM
        current_setting('oval.qa.proyecto')::UUID
    OR v_s.tipo_itinerario IS DISTINCT FROM 'solo_ida'
    OR v_s.gestor_id IS NOT NULL
    OR v_s.enviada_at IS NOT NULL
    OR v_s.confirmada_at IS NOT NULL
    THEN
        RAISE EXCEPTION
            'QA11A.20 FAIL: Cabecera duplicada incorrecta';
    END IF;

    RAISE NOTICE 'QA11A.20 PASS';

    IF NOT EXISTS (
        SELECT 1
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_id
          AND evento = 'duplicacion'
    ) THEN
        RAISE EXCEPTION
            'QA11A.21 FAIL: Historial inexistente';
    END IF;

    RAISE NOTICE 'QA11A.21 PASS';

END;
$$;

-- =========================================
-- 8. SEGURIDAD Y PRIVACIDAD
-- =========================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.otro'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.otro'),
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

        PERFORM public.duplicar_solicitud(
            current_setting('oval.qa.solicitud')::UUID,
            gen_random_uuid()
        );

    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA11A.22 FAIL: Duplicacion de solicitud ajena';
    END IF;

    RAISE NOTICE 'QA11A.22 PASS';

    v_rechazado := FALSE;

    BEGIN

        PERFORM 1
        FROM private.itinerarios_solicitados
        WHERE solicitud_id =
            current_setting('oval.qa.solicitud')::UUID;

    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA11A.23 FAIL: Acceso directo al snapshot';
    END IF;

    RAISE NOTICE 'QA11A.23 PASS';

    v_rechazado := FALSE;

    BEGIN

        PERFORM private.capturar_itinerario_solicitado(
            current_setting('oval.qa.solicitud')::UUID
        );

    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA11A.24 FAIL: Captura privada expuesta';
    END IF;

    RAISE NOTICE 'QA11A.24 PASS';

END;
$$;

RESET ROLE;

-- =========================================
-- 9. RESULTADO FINAL
-- =========================================

SELECT
    'QA-11A' AS bloque,
    'PASS' AS resultado,
    24 AS comprobaciones_superadas,
    'Itinerario solicitado, duplicacion y privacidad'
        AS descripcion;

ROLLBACK;