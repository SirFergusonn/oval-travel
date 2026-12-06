BEGIN;

-- =====================================================
-- OVAL TRAVEL
-- QA-11B: RESERVAS, COBERTURA PARCIAL Y PRIVACIDAD
-- Version corregida y consolidada
-- 30 comprobaciones
-- Todas las operaciones se revierten al finalizar
-- =====================================================

SELECT set_config('oval.qa.solicitante', id::text, true)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config('oval.qa.usuario_a', id::text, true)
FROM auth.users
WHERE email = 'consultor02@oval-travel.example';

SELECT set_config('oval.qa.usuario_b', id::text, true)
FROM auth.users
WHERE email = 'consultor03@oval-travel.example';

SELECT set_config('oval.qa.gestor', id::text, true)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

SELECT set_config('oval.qa.empleado_a', id::text, true)
FROM public.empleados
WHERE correo = 'consultor02@oval-travel.example';

SELECT set_config('oval.qa.empleado_b', id::text, true)
FROM public.empleados
WHERE correo = 'consultor03@oval-travel.example';

SELECT set_config('oval.qa.proyecto', id::text, true)
FROM public.proyectos
WHERE codigo = 'QA-001';

-- =====================================================
-- 1. CREAR SOLICITUD GRUPAL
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
    v_a UUID := current_setting('oval.qa.empleado_a')::UUID;
    v_b UUID := current_setting('oval.qa.empleado_b')::UUID;
    v_vuelo UUID := gen_random_uuid();
    v_traslado UUID := gen_random_uuid();
    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE + 30;
    v_viajeros JSONB;
    v_servicios JSONB;
BEGIN

    SELECT *
    INTO v_s
    FROM public.crear_borrador(
        gen_random_uuid(),
        current_setting('oval.qa.proyecto')::UUID,
        'solo_ida'
    );

    v_viajeros := jsonb_build_array(
        jsonb_build_object('empleado_id', v_a),
        jsonb_build_object('empleado_id', v_b)
    );

    v_servicios := jsonb_build_array(

        jsonb_build_object(
            'id', v_vuelo,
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
            'numero_vuelo', 'QA211',

            'viajeros', jsonb_build_array(

                jsonb_build_object(
                    'empleado_id', v_a,
                    'equipaje_mochila', true,
                    'equipaje_10kg', false,
                    'equipaje_15kg', false,
                    'equipaje_23kg', true,
                    'preferencia_asiento', 'ventana'
                ),

                jsonb_build_object(
                    'empleado_id', v_b,
                    'equipaje_mochila', true,
                    'equipaje_10kg', true,
                    'equipaje_15kg', false,
                    'equipaje_23kg', false,
                    'preferencia_asiento', 'pasillo'
                )

            )
        ),

        jsonb_build_object(
            'id', v_traslado,
            'tipo', 'traslado',
            'orden', 2,
            'ciudad_origen', 'Rionegro',
            'ciudad_destino', 'Medellin',
            'pais_origen', 'Colombia',
            'pais_destino', 'Colombia',
            'fecha_inicio', v_fecha,
            'hora_inicio', '09:30:00',
            'zona_horaria_inicio', 'America/Bogota',
            'sentido_traslado', 'desde_aeropuerto',
            'direccion_recogida', 'Aeropuerto QA - Recogida',
            'direccion_destino', 'Hotel QA - Destino',
            'tipo_transporte', 'transporte_autorizado',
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
            'QA11B.01 FAIL: Solicitud no enviada';
    END IF;

    PERFORM set_config(
        'oval.qa.solicitud', v_s.id::text, true
    );

    PERFORM set_config(
        'oval.qa.version', v_s.version::text, true
    );

    PERFORM set_config(
        'oval.qa.vuelo', v_vuelo::text, true
    );

    PERFORM set_config(
        'oval.qa.traslado', v_traslado::text, true
    );

    RAISE NOTICE 'QA11B.01 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 2. VALIDAR VIAJEROS Y ASIGNACIONES
-- =====================================================

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
BEGIN

    IF (
        SELECT count(*)
        FROM public.solicitud_viajeros
        WHERE solicitud_id = v_id
    ) <> 2

    OR EXISTS (
        SELECT 1
        FROM public.solicitud_viajeros sv
        JOIN public.profiles p
            ON p.empleado_id = sv.empleado_id
        WHERE sv.solicitud_id = v_id
          AND p.id =
              current_setting('oval.qa.solicitante')::UUID
    )
    THEN
        RAISE EXCEPTION
            'QA11B.02 FAIL: Viajeros incorrectos';
    END IF;

    RAISE NOTICE 'QA11B.02 PASS';

    IF (
        SELECT count(*)
        FROM public.servicio_viajeros
        WHERE solicitud_id = v_id
    ) <> 4
    THEN
        RAISE EXCEPTION
            'QA11B.03 FAIL: Asignaciones incorrectas';
    END IF;

    RAISE NOTICE 'QA11B.03 PASS';

END;
$$;

SELECT set_config('oval.qa.viajero_a', id::text, true)
FROM public.solicitud_viajeros
WHERE solicitud_id =
    current_setting('oval.qa.solicitud')::UUID
AND empleado_id =
    current_setting('oval.qa.empleado_a')::UUID;

SELECT set_config('oval.qa.viajero_b', id::text, true)
FROM public.solicitud_viajeros
WHERE solicitud_id =
    current_setting('oval.qa.solicitud')::UUID
AND empleado_id =
    current_setting('oval.qa.empleado_b')::UUID;

-- =====================================================
-- 3. VISIBILIDAD DEL SOLICITANTE NO VIAJERO
-- =====================================================

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_detalle JSONB;
BEGIN

    v_detalle := public.detalle_solicitud(
        current_setting('oval.qa.solicitud')::UUID
    );

    IF NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(
            v_detalle->'servicios'
        ) se
        WHERE se->>'tipo' = 'traslado'
          AND se->>'direccion_recogida' =
              'Aeropuerto QA - Recogida'
          AND se->>'direccion_destino' =
              'Hotel QA - Destino'
    )
    THEN
        RAISE EXCEPTION
            'QA11B.04 FAIL: Solicitante sin direcciones';
    END IF;

    RAISE NOTICE 'QA11B.04 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 4. INICIAR GESTION Y RESERVAR VUELO DEL VIAJERO A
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
        current_setting('oval.qa.solicitud')::UUID;
    v_s public.solicitudes%ROWTYPE;
    v_r JSONB;
    v_p RECORD;
    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE;
BEGIN

    SELECT *
    INTO v_s
    FROM public.tomar_solicitud(
        v_id,
        current_setting('oval.qa.version')::BIGINT
    );

    IF v_s.estado IS DISTINCT FROM 'en_gestion' THEN
        RAISE EXCEPTION
            'QA11B.05 FAIL: Gestion no iniciada';
    END IF;

    RAISE NOTICE 'QA11B.05 PASS';

    v_r := public.registrar_reserva(
        v_id,
        v_s.version,
        gen_random_uuid(),
        'vuelo',
        'Avianca',
        'QA11B-A',
        v_fecha,
        FALSE,
        NULL,
        'Observacion administrativa privada QA',
        450000,
        jsonb_build_array(
            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.vuelo')::UUID,
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_a')::UUID,
                'asiento_asignado', '12A'
            )
        )
    );

    IF v_r->>'estado' IS DISTINCT FROM 'en_gestion' THEN
        RAISE EXCEPTION
            'QA11B.06 FAIL: Confirmacion prematura';
    END IF;

    RAISE NOTICE 'QA11B.06 PASS';

    SELECT *
    INTO v_p
    FROM public.progreso_solicitud(v_id);

    IF v_p.total_servicios IS DISTINCT FROM 2
    OR v_p.servicios_gestionados IS DISTINCT FROM 0
    OR v_p.porcentaje IS DISTINCT FROM 0
    THEN
        RAISE EXCEPTION
            'QA11B.07 FAIL: Cobertura parcial incorrecta';
    END IF;

    RAISE NOTICE 'QA11B.07 PASS';

    PERFORM set_config(
        'oval.qa.reserva_a',
        COALESCE(v_r->>'reserva_id', v_r->>'id'),
        true
    );

    PERFORM set_config(
        'oval.qa.version',
        v_r->>'version',
        true
    );

END;
$$;

RESET ROLE;

-- =====================================================
-- 5. VALIDAR COBERTURA PARCIAL
-- =====================================================

DO $$
BEGIN

    IF private.servicio_cubierto(
        current_setting('oval.qa.vuelo')::UUID
    ) IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA11B.08 FAIL: Vuelo parcialmente cubierto';
    END IF;

    RAISE NOTICE 'QA11B.08 PASS';

    IF EXISTS (
        SELECT 1
        FROM public.historial_solicitudes
        WHERE solicitud_id =
            current_setting('oval.qa.solicitud')::UUID
          AND evento = 'confirmacion'
    )
    THEN
        RAISE EXCEPTION
            'QA11B.09 FAIL: Confirmacion prematura';
    END IF;

    RAISE NOTICE 'QA11B.09 PASS';

END;
$$;

-- =====================================================
-- 6. RESERVAR VUELO DEL VIAJERO B
-- =====================================================

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_r JSONB;
    v_p RECORD;
BEGIN

    v_r := public.registrar_reserva(
        v_id,
        current_setting('oval.qa.version')::BIGINT,
        gen_random_uuid(),
        'vuelo',
        'Avianca',
        'QA11B-B',
        timezone('America/Bogota', now())::DATE,
        FALSE,
        NULL,
        'Observacion administrativa privada QA',
        470000,
        jsonb_build_array(
            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.vuelo')::UUID,
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_b')::UUID,
                'asiento_asignado', '12C'
            )
        )
    );

    IF v_r->>'estado' IS DISTINCT FROM 'en_gestion' THEN
        RAISE EXCEPTION
            'QA11B.10 FAIL: Traslado pendiente ignorado';
    END IF;

    RAISE NOTICE 'QA11B.10 PASS';

    SELECT *
    INTO v_p
    FROM public.progreso_solicitud(v_id);

    IF v_p.total_servicios IS DISTINCT FROM 2
    OR v_p.servicios_gestionados IS DISTINCT FROM 1
    OR v_p.porcentaje IS DISTINCT FROM 50
    THEN
        RAISE EXCEPTION
            'QA11B.11 FAIL: Progreso esperado 50 por ciento';
    END IF;

    RAISE NOTICE 'QA11B.11 PASS';

    PERFORM set_config(
        'oval.qa.reserva_b',
        COALESCE(v_r->>'reserva_id', v_r->>'id'),
        true
    );

    PERFORM set_config(
        'oval.qa.version',
        v_r->>'version',
        true
    );

END;
$$;

RESET ROLE;

DO $$
BEGIN

    IF private.servicio_cubierto(
        current_setting('oval.qa.vuelo')::UUID
    ) IS DISTINCT FROM TRUE
    THEN
        RAISE EXCEPTION
            'QA11B.12 FAIL: Vuelo no cubierto';
    END IF;

    RAISE NOTICE 'QA11B.12 PASS';

END;
$$;

-- =====================================================
-- 7. RESERVA COMPARTIDA DE TRASLADO
-- =====================================================

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_r JSONB;
    v_p RECORD;
BEGIN

    v_r := public.registrar_reserva(
        v_id,
        current_setting('oval.qa.version')::BIGINT,
        gen_random_uuid(),
        'traslado',
        'Transporte QA',
        NULL,
        timezone('America/Bogota', now())::DATE,

        -- CORRECCION 1:
        -- La tarifa corporativa no aplica al traslado.
        NULL,

        'Recoger a ambos viajeros en el aeropuerto',
        'Observacion administrativa privada QA',
        NULL,

        jsonb_build_array(
            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.traslado')::UUID,
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_a')::UUID
            ),
            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.traslado')::UUID,
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_b')::UUID
            )
        )
    );

    IF v_r->>'estado' IS DISTINCT FROM 'confirmada' THEN
        RAISE EXCEPTION
            'QA11B.13 FAIL: Confirmacion no generada';
    END IF;

    RAISE NOTICE 'QA11B.13 PASS';

    SELECT *
    INTO v_p
    FROM public.progreso_solicitud(v_id);

    IF v_p.total_servicios IS DISTINCT FROM 2
    OR v_p.servicios_gestionados IS DISTINCT FROM 2
    OR v_p.porcentaje IS DISTINCT FROM 100
    THEN
        RAISE EXCEPTION
            'QA11B.14 FAIL: Progreso esperado 100 por ciento';
    END IF;

    RAISE NOTICE 'QA11B.14 PASS';

    PERFORM set_config(
        'oval.qa.reserva_traslado',
        COALESCE(v_r->>'reserva_id', v_r->>'id'),
        true
    );

    PERFORM set_config(
        'oval.qa.version',
        v_r->>'version',
        true
    );

END;
$$;

RESET ROLE;

-- =====================================================
-- 8. INTEGRIDAD OPERATIVA Y FINANCIERA
-- =====================================================

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
BEGIN

    IF (
        SELECT count(*)
        FROM public.reservas
        WHERE solicitud_id = v_id
    ) <> 3

    OR (
        SELECT count(*)
        FROM public.reserva_servicio_viajeros
        WHERE solicitud_id = v_id
    ) <> 4
    THEN
        RAISE EXCEPTION
            'QA11B.15 FAIL: Reservas o asignaciones incorrectas';
    END IF;

    RAISE NOTICE 'QA11B.15 PASS';

    IF (
        SELECT count(*)
        FROM public.movimientos_costos m
        JOIN public.reservas r
            ON r.id = m.reserva_id
        WHERE r.solicitud_id = v_id
    ) <> 2

    OR (
        SELECT sum(m.valor_cop)
        FROM public.movimientos_costos m
        JOIN public.reservas r
            ON r.id = m.reserva_id
        WHERE r.solicitud_id = v_id
    ) IS DISTINCT FROM 920000
    THEN
        RAISE EXCEPTION
            'QA11B.16 FAIL: Costos incorrectos';
    END IF;

    RAISE NOTICE 'QA11B.16 PASS';

    IF (
        SELECT count(*)
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_id
          AND evento = 'confirmacion'
    ) <> 1
    THEN
        RAISE EXCEPTION
            'QA11B.17 FAIL: Confirmacion duplicada';
    END IF;

    RAISE NOTICE 'QA11B.17 PASS';

END;
$$;

-- =====================================================
-- 9. PRIVACIDAD DEL VIAJERO A
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.usuario_a'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.usuario_a'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_reservas JSONB;
    v_detalle JSONB;
BEGIN

    -- CORRECCION 2:
    -- La RPC devuelve directamente un array JSONB.
    -- No aplicar jsonb_agg adicional.

    v_reservas := public.listar_mis_reservas(v_id);

    IF jsonb_typeof(v_reservas) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION
            'QA11B.18 FAIL: Retorno no es un array JSONB';
    END IF;

    IF jsonb_array_length(v_reservas) IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION
            'QA11B.18 FAIL: Reservas visibles incorrectas. Cantidad: %',
            jsonb_array_length(v_reservas);
    END IF;

    RAISE NOTICE 'QA11B.18 PASS';

    IF strpos(v_reservas::TEXT, 'QA11B-A') = 0
    OR strpos(v_reservas::TEXT, 'QA11B-B') > 0
    THEN
        RAISE EXCEPTION
            'QA11B.19 FAIL: Privacidad de localizadores';
    END IF;

    RAISE NOTICE 'QA11B.19 PASS';

    IF strpos(v_reservas::TEXT, 'Aeropuerto QA - Recogida') = 0
    OR strpos(v_reservas::TEXT, 'Hotel QA - Destino') = 0
    THEN
        RAISE EXCEPTION
            'QA11B.20 FAIL: Direcciones no visibles';
    END IF;

    RAISE NOTICE 'QA11B.20 PASS';

    IF NOT jsonb_path_exists(
        v_reservas,
        '$.**.asiento_asignado ? (@ == "12A")'
    )
    OR jsonb_path_exists(
        v_reservas,
        '$.**.asiento_asignado ? (@ == "12C")'
    )
    THEN
        RAISE EXCEPTION
            'QA11B.21 FAIL: Asiento de reserva incorrecto';
    END IF;

    RAISE NOTICE 'QA11B.21 PASS';

    v_detalle := public.detalle_solicitud(v_id);

    IF v_detalle IS NULL
    OR NOT jsonb_path_exists(
        v_detalle,
        '$.**.asiento_asignado ? (@ == "12A")'
    )
    OR jsonb_path_exists(
        v_detalle,
        '$.**.asiento_asignado ? (@ == "12C")'
    )
    THEN
        RAISE EXCEPTION
            'QA11B.22 FAIL: Asiento inconsistente en detalle';
    END IF;

    RAISE NOTICE 'QA11B.22 PASS';

    IF strpos(
        v_reservas::TEXT,
        'Observacion administrativa privada QA'
    ) > 0

    OR strpos(v_reservas::TEXT, '"valor_cop"') > 0
    OR strpos(v_reservas::TEXT, '"costo_neto_cop"') > 0
    OR strpos(v_reservas::TEXT, '"observaciones_administrativas"') > 0
    THEN
        RAISE EXCEPTION
            'QA11B.23 FAIL: Informacion administrativa expuesta';
    END IF;

    RAISE NOTICE 'QA11B.23 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 10. PRIVACIDAD DEL VIAJERO B
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.usuario_b'),
    true
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.usuario_b'),
        'role', 'authenticated'
    )::text,
    true
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_reservas JSONB;
    v_detalle JSONB;
BEGIN

    v_reservas := public.listar_mis_reservas(v_id);

    IF jsonb_typeof(v_reservas) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION
            'QA11B.24 FAIL: Retorno no es un array JSONB';
    END IF;

    IF jsonb_array_length(v_reservas) IS DISTINCT FROM 2
    OR strpos(v_reservas::TEXT, 'QA11B-B') = 0
    OR strpos(v_reservas::TEXT, 'QA11B-A') > 0
    THEN
        RAISE EXCEPTION
            'QA11B.24 FAIL: Reservas del viajero B. Cantidad: %',
            jsonb_array_length(v_reservas);
    END IF;

    RAISE NOTICE 'QA11B.24 PASS';

    IF NOT jsonb_path_exists(
        v_reservas,
        '$.**.asiento_asignado ? (@ == "12C")'
    )
    OR jsonb_path_exists(
        v_reservas,
        '$.**.asiento_asignado ? (@ == "12A")'
    )
    THEN
        RAISE EXCEPTION
            'QA11B.25 FAIL: Asiento del viajero B';
    END IF;

    RAISE NOTICE 'QA11B.25 PASS';

    v_detalle := public.detalle_solicitud(v_id);

    IF v_detalle IS NULL
    OR NOT jsonb_path_exists(
        v_detalle,
        '$.**.asiento_asignado ? (@ == "12C")'
    )
    OR jsonb_path_exists(
        v_detalle,
        '$.**.asiento_asignado ? (@ == "12A")'
    )
    THEN
        RAISE EXCEPTION
            'QA11B.26 FAIL: Detalle del viajero B';
    END IF;

    RAISE NOTICE 'QA11B.26 PASS';

    IF strpos(v_reservas::TEXT, 'Aeropuerto QA - Recogida') = 0
    OR strpos(v_reservas::TEXT, 'Hotel QA - Destino') = 0
    THEN
        RAISE EXCEPTION
            'QA11B.27 FAIL: Traslado del viajero B';
    END IF;

    RAISE NOTICE 'QA11B.27 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 11. PRIVACIDAD DEL SOLICITANTE NO VIAJERO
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
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_reservas JSONB;
    v_detalle JSONB;
BEGIN

    v_reservas := public.listar_mis_reservas(v_id);

    IF jsonb_typeof(v_reservas) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION
            'QA11B.28 FAIL: Retorno no es un array JSONB';
    END IF;

    IF jsonb_array_length(v_reservas) IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION
            'QA11B.28 FAIL: Reservas personales expuestas. Cantidad: %',
            jsonb_array_length(v_reservas);
    END IF;

    RAISE NOTICE 'QA11B.28 PASS';

    v_detalle := public.detalle_solicitud(v_id);

    IF v_detalle IS NULL
    OR strpos(v_detalle::TEXT, 'Aeropuerto QA - Recogida') = 0
    OR strpos(v_detalle::TEXT, 'Hotel QA - Destino') = 0
    THEN
        RAISE EXCEPTION
            'QA11B.29 FAIL: Direcciones no visibles';
    END IF;

    RAISE NOTICE 'QA11B.29 PASS';

    IF strpos(v_detalle::TEXT, 'QA11B-A') > 0
    OR strpos(v_detalle::TEXT, 'QA11B-B') > 0

    OR jsonb_path_exists(
        v_detalle,
        '$.**.asiento_asignado ? (@ == "12A")'
    )

    OR jsonb_path_exists(
        v_detalle,
        '$.**.asiento_asignado ? (@ == "12C")'
    )

    OR strpos(
        v_detalle::TEXT,
        'Observacion administrativa privada QA'
    ) > 0
    THEN
        RAISE EXCEPTION
            'QA11B.30 FAIL: Datos privados expuestos';
    END IF;

    RAISE NOTICE 'QA11B.30 PASS';

END;
$$;

RESET ROLE;

-- =====================================================
-- 12. RESULTADO FINAL
-- =====================================================

SELECT
    'QA-11B' AS bloque,
    'PASS' AS resultado,
    30 AS comprobaciones_superadas,
    920000 AS costo_total_cop,
    'Cobertura parcial, reservas y privacidad' AS descripcion;

ROLLBACK;