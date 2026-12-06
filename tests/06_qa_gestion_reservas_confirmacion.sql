BEGIN;

-- OVAL TRAVEL
-- QA-03 y QA-04
-- Gestion administrativa, reservas y confirmacion.
-- Todos los registros operativos se revierten.

-- =========================================
-- 1. CONTEXTO DE PRUEBA
-- =========================================

SELECT set_config(
    'oval.qa.consultor',
    id::TEXT,
    TRUE
)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config(
    'oval.qa.gestor',
    id::TEXT,
    TRUE
)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

SELECT set_config(
    'oval.qa.empleado',
    id::TEXT,
    TRUE
)
FROM public.empleados
WHERE correo = 'consultor01@oval-travel.example';

SELECT set_config(
    'oval.qa.proyecto',
    id::TEXT,
    TRUE
)
FROM public.proyectos
WHERE codigo = 'QA-001';

-- =========================================
-- 2. SIMULAR SESION DEL CONSULTOR
-- =========================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.consultor'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.consultor'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_empleado UUID :=
        current_setting('oval.qa.empleado')::UUID;

    v_fecha DATE :=
        (now() AT TIME ZONE 'America/Bogota')::DATE + 15;

    v_regreso DATE := v_fecha + 2;

    v_viajeros JSONB;

    v_asignaciones JSONB;

    v_servicios JSONB;

    v_solicitud public.solicitudes%ROWTYPE;

BEGIN

    v_viajeros := jsonb_build_array(
        jsonb_build_object(
            'empleado_id', v_empleado
        )
    );

    v_asignaciones := jsonb_build_array(
        jsonb_build_object(
            'empleado_id', v_empleado
        )
    );

    v_servicios := jsonb_build_array(

        -- Vuelo de ida.

        jsonb_build_object(
            'id', gen_random_uuid(),
            'tipo', 'vuelo',
            'orden', 1,
            'ciudad_origen', 'Bogota',
            'ciudad_destino', 'Medellin',
            'pais_origen', 'Colombia',
            'pais_destino', 'Colombia',
            'aeropuerto_origen', 'BOG',
            'aeropuerto_destino', 'MDE',
            'aerolinea', 'Aerolinea QA',
            'numero_vuelo', 'QA101',
            'fecha_inicio', v_fecha,
            'fecha_fin', v_fecha,
            'hora_inicio', '07:30',
            'hora_fin', '08:35',
            'zona_horaria_inicio', 'America/Bogota',
            'zona_horaria_fin', 'America/Bogota',
            'viajeros', v_asignaciones
        ),

        -- Vuelo de regreso.

        jsonb_build_object(
            'id', gen_random_uuid(),
            'tipo', 'vuelo',
            'orden', 2,
            'ciudad_origen', 'Medellin',
            'ciudad_destino', 'Bogota',
            'pais_origen', 'Colombia',
            'pais_destino', 'Colombia',
            'aeropuerto_origen', 'MDE',
            'aeropuerto_destino', 'BOG',
            'aerolinea', 'Aerolinea QA',
            'numero_vuelo', 'QA102',
            'fecha_inicio', v_regreso,
            'fecha_fin', v_regreso,
            'hora_inicio', '18:00',
            'hora_fin', '19:05',
            'zona_horaria_inicio', 'America/Bogota',
            'zona_horaria_fin', 'America/Bogota',
            'viajeros', v_asignaciones
        ),

        -- Hotel.

        jsonb_build_object(
            'id', gen_random_uuid(),
            'tipo', 'hotel',
            'orden', 3,
            'ciudad_destino', 'Medellin',
            'pais_destino', 'Colombia',
            'nombre_hotel', 'Hotel QA',
            'direccion_hotel', 'Direccion ficticia QA',
            'fecha_inicio', v_fecha,
            'fecha_fin', v_regreso,
            'tipo_habitacion', 'individual',
            'cantidad_habitaciones', 1,
            'servicios_hotel', 'Desayuno',
            'viajeros', v_asignaciones
        ),

        -- Traslado de ida.

        jsonb_build_object(
            'id', gen_random_uuid(),
            'tipo', 'traslado',
            'orden', 4,
            'ciudad_origen', 'Rionegro',
            'ciudad_destino', 'Medellin',
            'fecha_inicio', v_fecha,
            'hora_inicio', '09:00',
            'zona_horaria_inicio', 'America/Bogota',
            'sentido_traslado', 'desde_aeropuerto',
            'direccion_recogida', 'Aeropuerto MDE',
            'direccion_destino', 'Hotel QA',
            'tipo_transporte', 'transporte_autorizado',
            'viajeros', v_asignaciones
        ),

        -- Traslado de regreso.

        jsonb_build_object(
            'id', gen_random_uuid(),
            'tipo', 'traslado',
            'orden', 5,
            'ciudad_origen', 'Medellin',
            'ciudad_destino', 'Rionegro',
            'fecha_inicio', v_regreso,
            'hora_inicio', '15:00',
            'zona_horaria_inicio', 'America/Bogota',
            'sentido_traslado', 'hacia_aeropuerto',
            'direccion_recogida', 'Hotel QA',
            'direccion_destino', 'Aeropuerto MDE',
            'tipo_transporte', 'uber_taxi',
            'viajeros', v_asignaciones
        )

    );

    v_solicitud := public.crear_borrador(
        gen_random_uuid(),
        current_setting('oval.qa.proyecto')::UUID,
        'ida_vuelta'
    );

    v_solicitud := public.guardar_itinerario(
        v_solicitud.id,
        v_solicitud.version,
        v_viajeros,
        v_servicios
    );

    v_solicitud := public.enviar_solicitud(
        v_solicitud.id,
        v_solicitud.version
    );

    -- QA-03.01

    IF v_solicitud.estado
        IS DISTINCT FROM 'pendiente'
    THEN
        RAISE EXCEPTION
            'QA-03.01 FAIL: Solicitud no enviada';
    END IF;

    RAISE NOTICE
        'QA-03.01 PASS: Solicitud pendiente';

    PERFORM set_config(
        'oval.qa.solicitud',
        v_solicitud.id::TEXT,
        TRUE
    );

    PERFORM set_config(
        'oval.qa.version',
        v_solicitud.version::TEXT,
        TRUE
    );

    PERFORM set_config(
        'oval.qa.viajeros',
        v_viajeros::TEXT,
        TRUE
    );

    PERFORM set_config(
        'oval.qa.servicios',
        v_servicios::TEXT,
        TRUE
    );

END;
$$;

-- =========================================
-- 3. PREPARAR REFERENCIAS INTERNAS
-- =========================================

RESET ROLE;

SELECT set_config(
    'oval.qa.viajero',
    id::TEXT,
    TRUE
)
FROM public.solicitud_viajeros
WHERE solicitud_id =
    current_setting('oval.qa.solicitud')::UUID
AND empleado_id =
    current_setting('oval.qa.empleado')::UUID;

SELECT set_config(
    'oval.qa.plan_reservas',
    jsonb_agg(
        jsonb_build_object(
            'servicio_id', id,
            'tipo', tipo,
            'valor_cop',
                CASE
                    WHEN tipo = 'vuelo'
                         AND ciudad_origen = 'Bogota'
                    THEN 450000
                    WHEN tipo = 'vuelo'
                    THEN 380000
                    WHEN tipo = 'hotel'
                    THEN 520000
                    ELSE NULL
                END
        )
        ORDER BY orden, id
    )::TEXT,
    TRUE
)
FROM public.servicios
WHERE solicitud_id =
    current_setting('oval.qa.solicitud')::UUID
AND NOT cancelado;

-- =========================================
-- 4. SIMULAR SESION DEL GESTOR
-- =========================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.gestor'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.gestor'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_repetida public.solicitudes%ROWTYPE;

    v_progreso RECORD;

BEGIN

    v_solicitud := public.tomar_solicitud(
        current_setting('oval.qa.solicitud')::UUID,
        current_setting('oval.qa.version')::BIGINT
    );

    -- QA-03.02

    IF v_solicitud.estado
        IS DISTINCT FROM 'en_gestion'
    THEN
        RAISE EXCEPTION
            'QA-03.02 FAIL: Estado de gestion';
    END IF;

    RAISE NOTICE
        'QA-03.02 PASS: Gestion iniciada';

    -- QA-03.03

    IF v_solicitud.gestor_id IS DISTINCT FROM
        current_setting('oval.qa.gestor')::UUID

        OR v_solicitud.gestion_iniciada_at IS NULL

    THEN
        RAISE EXCEPTION
            'QA-03.03 FAIL: Responsable no asignado';
    END IF;

    RAISE NOTICE
        'QA-03.03 PASS: Responsable asignado';

    -- QA-03.04

    v_repetida := public.tomar_solicitud(
        v_solicitud.id,
        v_solicitud.version
    );

    IF v_repetida.version
        IS DISTINCT FROM v_solicitud.version
    THEN
        RAISE EXCEPTION
            'QA-03.04 FAIL: Toma no idempotente';
    END IF;

    RAISE NOTICE
        'QA-03.04 PASS: Toma idempotente';

    -- QA-03.05

    SELECT *
    INTO v_progreso
    FROM public.progreso_solicitud(
        v_solicitud.id
    );

    IF v_progreso.total_servicios
        IS DISTINCT FROM 5::BIGINT

        OR v_progreso.servicios_gestionados
        IS DISTINCT FROM 0::BIGINT

        OR v_progreso.servicios_pendientes
        IS DISTINCT FROM 5::BIGINT

        OR v_progreso.porcentaje
        IS DISTINCT FROM 0::NUMERIC

    THEN
        RAISE EXCEPTION
            'QA-03.05 FAIL: Progreso inicial';
    END IF;

    RAISE NOTICE
        'QA-03.05 PASS: Cobertura inicial 0 de 5';

    PERFORM set_config(
        'oval.qa.version',
        v_solicitud.version::TEXT,
        TRUE
    );

END;
$$;

-- =========================================
-- 5. BLOQUEAR EDICION DEL CONSULTOR
-- =========================================

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.consultor'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.consultor'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_rechazado BOOLEAN := FALSE;

BEGIN

    -- QA-03.06

    BEGIN

        PERFORM public.editar_solicitud_pendiente(
            current_setting('oval.qa.solicitud')::UUID,
            current_setting('oval.qa.version')::BIGINT,
            current_setting('oval.qa.proyecto')::UUID,
            'ida_vuelta',
            'QA - Edicion no autorizada',
            current_setting('oval.qa.viajeros')::JSONB,
            current_setting('oval.qa.servicios')::JSONB
        );

    EXCEPTION

        WHEN SQLSTATE '42501'
          OR SQLSTATE 'P0001'
        THEN

            v_rechazado := TRUE;

            RAISE NOTICE
                'Rechazo recibido: %', SQLERRM;

    END;

    IF NOT v_rechazado THEN

        RAISE EXCEPTION
            'QA-03.06 FAIL: Edicion durante gestion';

    END IF;

    RAISE NOTICE
        'QA-03.06 PASS: Edicion bloqueada';

END;
$$;

-- =========================================
-- 6. REGISTRAR RESERVAS COMO GESTOR
-- =========================================

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.gestor'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.gestor'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_solicitud UUID :=
        current_setting('oval.qa.solicitud')::UUID;

    v_viajero UUID :=
        current_setting('oval.qa.viajero')::UUID;

    v_version BIGINT :=
        current_setting('oval.qa.version')::BIGINT;

    v_item JSONB;

    v_tipo public.tipo_servicio;

    v_clave UUID;

    v_asignaciones JSONB;

    v_resultado JSONB;

    v_reintento JSONB;

    v_progreso RECORD;

    v_valor NUMERIC;

    v_tarifa BOOLEAN;

    v_localizador TEXT;

    v_contador INTEGER := 0;

    v_rechazado BOOLEAN;

    v_fecha DATE :=
        (now() AT TIME ZONE 'America/Bogota')::DATE;

BEGIN

    FOR v_item IN

        SELECT value
        FROM jsonb_array_elements(
            current_setting('oval.qa.plan_reservas')::JSONB
        )

    LOOP

        v_contador := v_contador + 1;

        v_tipo :=
            (v_item->>'tipo')::public.tipo_servicio;

        v_valor :=
            (v_item->>'valor_cop')::NUMERIC;

        v_clave := gen_random_uuid();

        v_tarifa :=
            CASE
                WHEN v_tipo = 'traslado'
                THEN NULL
                ELSE TRUE
            END;

        v_localizador :=
            CASE
                WHEN v_tipo = 'traslado'
                THEN NULL
                ELSE 'QA-PNR-' || v_contador::TEXT
            END;

        v_asignaciones := jsonb_build_array(
            jsonb_build_object(
                'servicio_id',
                    (v_item->>'servicio_id')::UUID,
                'solicitud_viajero_id',
                    v_viajero,
                'asiento_asignado',
                    CASE
                        WHEN v_tipo = 'vuelo'
                        THEN '12A'
                        ELSE NULL
                    END
            )
        );

        v_resultado := public.registrar_reserva(
            v_solicitud,
            v_version,
            v_clave,
            v_tipo,
            'Proveedor QA',
            v_localizador,
            v_fecha,
            v_tarifa,
            'Instrucciones ficticias QA',
            'Observacion administrativa QA',
            v_valor,
            v_asignaciones
        );

        -- QA-03.07: Registro valido.

        IF (v_resultado->>'reserva_id') IS NULL

            OR (v_resultado->>'registro_existente')::BOOLEAN
                IS DISTINCT FROM FALSE

            OR (v_resultado->>'version')::BIGINT IS NULL

            OR (v_resultado->>'version')::BIGINT <= v_version

        THEN

            RAISE EXCEPTION
                'QA-03.07 FAIL: Registro de reserva %',
                v_contador;

        END IF;

        v_version :=
            (v_resultado->>'version')::BIGINT;

        -- QA-03.08: Reintento idempotente.

        v_reintento := public.registrar_reserva(
            v_solicitud,
            v_version,
            v_clave,
            v_tipo,
            'Proveedor QA',
            v_localizador,
            v_fecha,
            v_tarifa,
            'Instrucciones ficticias QA',
            'Observacion administrativa QA',
            v_valor,
            v_asignaciones
        );

        IF v_reintento->>'reserva_id'
            IS DISTINCT FROM
            v_resultado->>'reserva_id'

            OR (v_reintento->>'registro_existente')::BOOLEAN
                IS DISTINCT FROM TRUE

            OR (v_reintento->>'version')::BIGINT
                IS DISTINCT FROM v_version

        THEN

            RAISE EXCEPTION
                'QA-03.08 FAIL: Reserva duplicada';

        END IF;

        -- QA-03.09: Impedir doble cobertura.
        -- Se comprueba antes de confirmar.

        IF v_contador = 1 THEN

            v_rechazado := FALSE;

            BEGIN

                PERFORM public.registrar_reserva(
                    v_solicitud,
                    v_version,
                    gen_random_uuid(),
                    v_tipo,
                    'Proveedor QA',
                    'QA-DUPLICADO',
                    v_fecha,
                    v_tarifa,
                    'Instrucciones QA',
                    NULL,
                    v_valor,
                    v_asignaciones
                );

            EXCEPTION

                WHEN SQLSTATE 'P0001' THEN

                    IF SQLERRM NOT LIKE
                        '%ya tiene una reserva activa%'
                    THEN
                        RAISE;
                    END IF;

                    v_rechazado := TRUE;

            END;

            IF NOT v_rechazado THEN

                RAISE EXCEPTION
                    'QA-03.09 FAIL: Doble cobertura';

            END IF;

            RAISE NOTICE
                'QA-03.09 PASS: Doble cobertura rechazada';

        END IF;

        -- QA-03.10: Progreso incremental.

        SELECT *
        INTO v_progreso
        FROM public.progreso_solicitud(
            v_solicitud
        );

        IF v_progreso.total_servicios
            IS DISTINCT FROM 5::BIGINT

            OR v_progreso.servicios_gestionados
            IS DISTINCT FROM v_contador::BIGINT

            OR v_progreso.servicios_pendientes
            IS DISTINCT FROM (5 - v_contador)::BIGINT

            OR v_progreso.porcentaje
            IS DISTINCT FROM (v_contador * 20)::NUMERIC

        THEN

            RAISE EXCEPTION
                'QA-03.10 FAIL: Progreso incorrecto';

        END IF;

        -- QA-04.01: No confirmar prematuramente.

        IF v_contador < 5 THEN

            IF v_resultado->>'estado'
                IS DISTINCT FROM 'en_gestion'

                OR (v_resultado->>'confirmada')::BOOLEAN
                    IS DISTINCT FROM FALSE

            THEN

                RAISE EXCEPTION
                    'QA-04.01 FAIL: Confirmacion prematura';

            END IF;

        ELSE

            -- QA-04.02: Confirmacion automatica.

            IF v_resultado->>'estado'
                IS DISTINCT FROM 'confirmada'

                OR (v_resultado->>'confirmada')::BOOLEAN
                    IS DISTINCT FROM TRUE

            THEN

                RAISE EXCEPTION
                    'QA-04.02 FAIL: No confirmada';

            END IF;

        END IF;

        RAISE NOTICE
            'Reserva % de 5 registrada. Progreso: % %',
            v_contador,
            v_progreso.porcentaje,
            '%';

    END LOOP;

    IF v_contador <> 5 THEN

        RAISE EXCEPTION
            'Cantidad inesperada de servicios';

    END IF;

    RAISE NOTICE
        'QA-03.07 PASS: Cinco reservas registradas';

    RAISE NOTICE
        'QA-03.08 PASS: Reintentos idempotentes';

    RAISE NOTICE
        'QA-03.10 PASS: Progreso incremental';

    RAISE NOTICE
        'QA-04.01 PASS: Sin confirmacion prematura';

    RAISE NOTICE
        'QA-04.02 PASS: Confirmacion automatica';

END;
$$;

-- =========================================
-- 7. VERIFICACIONES INTERNAS
-- =========================================

RESET ROLE;

DO $$
DECLARE

    v_solicitud UUID :=
        current_setting('oval.qa.solicitud')::UUID;

    v_total NUMERIC;

BEGIN

    -- QA-03.11: Cinco reservas activas.

    IF (
        SELECT count(*)
        FROM public.reservas
        WHERE solicitud_id = v_solicitud
        AND NOT cancelada
    ) <> 5 THEN

        RAISE EXCEPTION
            'QA-03.11 FAIL: Cantidad de reservas';

    END IF;

    -- QA-03.12: Cinco asignaciones.

    IF (
        SELECT count(*)
        FROM public.reserva_servicio_viajeros
        WHERE solicitud_id = v_solicitud
    ) <> 5 THEN

        RAISE EXCEPTION
            'QA-03.12 FAIL: Asignaciones de reservas';

    END IF;

    -- QA-03.13: Tres movimientos de compra.

    IF (
        SELECT count(*)
        FROM public.movimientos_costos m
        JOIN public.reservas r
            ON r.id = m.reserva_id
        WHERE r.solicitud_id = v_solicitud
        AND m.tipo_movimiento = 'compra'
    ) <> 3 THEN

        RAISE EXCEPTION
            'QA-03.13 FAIL: Movimientos de compra';

    END IF;

    -- QA-03.14: Costo total.

    SELECT COALESCE(sum(m.valor_cop), 0)
    INTO v_total
    FROM public.movimientos_costos m
    JOIN public.reservas r
        ON r.id = m.reserva_id
    WHERE r.solicitud_id = v_solicitud;

    IF v_total IS DISTINCT FROM 1350000::NUMERIC THEN

        RAISE EXCEPTION
            'QA-03.14 FAIL: Costo total %, esperado 1350000',
            v_total;

    END IF;

    -- QA-03.15: Traslados sin costos.

    IF EXISTS (
        SELECT 1
        FROM public.movimientos_costos m
        JOIN public.reservas r
            ON r.id = m.reserva_id
        WHERE r.solicitud_id = v_solicitud
        AND r.tipo = 'traslado'
    ) THEN

        RAISE EXCEPTION
            'QA-03.15 FAIL: Costo de traslado';

    END IF;

    -- QA-03.16: Historial de reservas.

    IF (
        SELECT count(*)
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_solicitud
        AND evento = 'reserva_registrada'
    ) <> 5 THEN

        RAISE EXCEPTION
            'QA-03.16 FAIL: Historial de reservas';

    END IF;

    -- QA-04.03: Cobertura completa.

    IF EXISTS (
        SELECT 1
        FROM public.servicios
        WHERE solicitud_id = v_solicitud
        AND NOT cancelado
        AND NOT private.servicio_cubierto(id)
    ) THEN

        RAISE EXCEPTION
            'QA-04.03 FAIL: Servicios sin cobertura';

    END IF;

    -- QA-04.04: Estado persistido.

    IF NOT EXISTS (
        SELECT 1
        FROM public.solicitudes
        WHERE id = v_solicitud
        AND estado = 'confirmada'
        AND confirmada_at IS NOT NULL
    ) THEN

        RAISE EXCEPTION
            'QA-04.04 FAIL: Confirmacion no persistida';

    END IF;

    -- QA-04.05: Evento unico de confirmacion.

    IF (
        SELECT count(*)
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_solicitud
        AND evento = 'confirmacion'
    ) <> 1 THEN

        RAISE EXCEPTION
            'QA-04.05 FAIL: Evento de confirmacion';

    END IF;

    -- QA-04.06: Notificacion unica.

    IF (
        SELECT count(*)
        FROM public.notificaciones
        WHERE solicitud_id = v_solicitud
        AND tipo = 'solicitud_confirmada'
        AND destinatario_id =
            current_setting('oval.qa.consultor')::UUID
    ) <> 1 THEN

        RAISE EXCEPTION
            'QA-04.06 FAIL: Notificacion de confirmacion';

    END IF;

    RAISE NOTICE
        'QA-03.11 a QA-03.16 PASS: Integridad y costos';

    RAISE NOTICE
        'QA-04.03 a QA-04.06 PASS: Confirmacion y trazabilidad';

END;
$$;

-- =========================================
-- 8. CONSULTA PERSONAL DEL VIAJERO
-- =========================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.consultor'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.consultor'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_reservas JSONB;

BEGIN

    v_reservas := public.listar_mis_reservas(
        current_setting('oval.qa.solicitud')::UUID
    );

    -- QA-04.07: Acceso a reservas propias.

    IF jsonb_typeof(v_reservas)
        IS DISTINCT FROM 'array'

        OR jsonb_array_length(v_reservas) <> 5

    THEN

        RAISE EXCEPTION
            'QA-04.07 FAIL: Reservas personales';

    END IF;

    -- QA-04.08: Datos administrativos ocultos.

    IF v_reservas::TEXT LIKE
        '%Observacion administrativa QA%'

        OR EXISTS (
            SELECT 1
            FROM jsonb_array_elements(v_reservas) r
            WHERE r.value ? 'valor_cop'
            OR r.value ? 'observaciones_administrativas'
            OR r.value ? 'tarifa_corporativa'
        )

    THEN

        RAISE EXCEPTION
            'QA-04.08 FAIL: Exposicion administrativa';

    END IF;

    -- QA-04.09: Localizadores individuales.

    IF (
        SELECT count(*)
        FROM jsonb_array_elements(v_reservas) r
        WHERE r.value->>'tipo' IN ('vuelo', 'hotel')
        AND r.value->>'localizador' IS NOT NULL
        AND (r.value->>'reserva_compartida')::BOOLEAN
            IS FALSE
    ) <> 3 THEN

        RAISE EXCEPTION
            'QA-04.09 FAIL: Localizadores individuales';

    END IF;

    RAISE NOTICE
        'QA-04.07 PASS: Reservas personales visibles';

    RAISE NOTICE
        'QA-04.08 PASS: Datos administrativos protegidos';

    RAISE NOTICE
        'QA-04.09 PASS: Localizadores individuales';

END;
$$;

-- =========================================
-- 9. RESULTADOS FINALES
-- =========================================

RESET ROLE;

SELECT
    'QA-03' AS bloque,
    'PASS' AS resultado,
    16 AS pruebas_superadas,
    'Gestion, reservas, cobertura y costos'
        AS descripcion

UNION ALL

SELECT
    'QA-04',
    'PASS',
    9,
    'Confirmacion automatica y consulta personal'

UNION ALL

SELECT
    'TOTAL',
    'PASS',
    25,
    'Pruebas de gestion y confirmacion superadas';

ROLLBACK;