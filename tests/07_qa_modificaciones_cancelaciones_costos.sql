BEGIN;

-- OVAL TRAVEL
-- QA-05: Modificaciones, cancelaciones y costos.
-- Datos sinteticos. Todas las operaciones se revierten.

SELECT set_config(
    'oval.qa.consultor',
    id::text,
    true
)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config(
    'oval.qa.gestor',
    id::text,
    true
)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

SELECT set_config(
    'oval.qa.proyecto',
    id::text,
    true
)
FROM public.proyectos
WHERE codigo = 'QA-001';

SELECT set_config(
    'oval.qa.empleado',
    id::text,
    true
)
FROM public.empleados
WHERE correo = 'consultor01@oval-travel.example';

-- =========================================
-- 1. CREAR SOLICITUD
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
    v_ida UUID := gen_random_uuid();
    v_regreso UUID := gen_random_uuid();
    v_hotel UUID := gen_random_uuid();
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
        'ida_vuelta'
    );

    v_viajeros := jsonb_build_array(
        jsonb_build_object(
            'empleado_id', v_empleado
        )
    );

    v_servicios := jsonb_build_array(

        jsonb_build_object(
            'id', v_ida,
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
            'numero_vuelo', 'QA101',
            'viajeros', v_viajeros
        ),

        jsonb_build_object(
            'id', v_hotel,
            'tipo', 'hotel',
            'orden', 2,
            'ciudad_destino', 'Medellin',
            'pais_destino', 'Colombia',
            'fecha_inicio', v_fecha,
            'fecha_fin', v_fecha + 2,
            'nombre_hotel', 'Hotel QA',
            'direccion_hotel', 'Direccion sintetica QA',
            'tipo_habitacion', 'individual',
            'cantidad_habitaciones', 1,
            'viajeros', v_viajeros
        ),

        jsonb_build_object(
            'id', v_regreso,
            'tipo', 'vuelo',
            'orden', 3,
            'ciudad_origen', 'Medellin',
            'ciudad_destino', 'Bogota',
            'pais_origen', 'Colombia',
            'pais_destino', 'Colombia',
            'aeropuerto_origen', 'MDE',
            'aeropuerto_destino', 'BOG',
            'fecha_inicio', v_fecha + 2,
            'fecha_fin', v_fecha + 2,
            'hora_inicio', '18:00:00',
            'hora_fin', '19:00:00',
            'zona_horaria_inicio', 'America/Bogota',
            'zona_horaria_fin', 'America/Bogota',
            'aerolinea', 'Avianca',
            'numero_vuelo', 'QA102',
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

    IF v_s.estado <> 'pendiente' THEN
        RAISE EXCEPTION
            'QA05.01 FAIL: Solicitud no enviada';
    END IF;

    PERFORM set_config(
        'oval.qa.solicitud', v_s.id::TEXT, true
    );

    PERFORM set_config(
        'oval.qa.version', v_s.version::TEXT, true
    );

    PERFORM set_config(
        'oval.qa.ida', v_ida::TEXT, true
    );

    PERFORM set_config(
        'oval.qa.regreso', v_regreso::TEXT, true
    );

    PERFORM set_config(
        'oval.qa.hotel', v_hotel::TEXT, true
    );

    RAISE NOTICE 'QA05.01 PASS';

END;
$$;

RESET ROLE;

SELECT set_config(
    'oval.qa.viajero',
    id::TEXT,
    true
)
FROM public.solicitud_viajeros
WHERE solicitud_id =
    current_setting('oval.qa.solicitud')::UUID
AND empleado_id =
    current_setting('oval.qa.empleado')::UUID;

-- =========================================
-- 2. GESTION Y RESERVAS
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
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_version BIGINT :=
        current_setting('oval.qa.version')::BIGINT;
    v_viajero UUID :=
        current_setting('oval.qa.viajero')::UUID;
    v_s public.solicitudes%ROWTYPE;
    v_resultado JSONB;
    v_reserva UUID;
    v_item RECORD;
    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE;
BEGIN

    SELECT *
    INTO v_s
    FROM public.tomar_solicitud(
        v_id,
        v_version
    );

    IF v_s.estado <> 'en_gestion' THEN
        RAISE EXCEPTION
            'QA05.02 FAIL: Gestion no iniciada';
    END IF;

    v_version := v_s.version;

    RAISE NOTICE 'QA05.02 PASS';

    FOR v_item IN

        SELECT *
        FROM (
            VALUES
            (
                current_setting('oval.qa.ida')::UUID,
                'vuelo'::public.tipo_servicio,
                'Avianca'::TEXT,
                'QAIDA01'::TEXT,
                450000::NUMERIC,
                'ida'::TEXT
            ),
            (
                current_setting('oval.qa.hotel')::UUID,
                'hotel'::public.tipo_servicio,
                'Hotel QA'::TEXT,
                'QAHOT01'::TEXT,
                380000::NUMERIC,
                'hotel'::TEXT
            ),
            (
                current_setting('oval.qa.regreso')::UUID,
                'vuelo'::public.tipo_servicio,
                'Avianca'::TEXT,
                'QAREG01'::TEXT,
                520000::NUMERIC,
                'regreso'::TEXT
            )
        ) AS t(
            servicio_id,
            tipo,
            proveedor,
            localizador,
            valor,
            etiqueta
        )

    LOOP

        v_resultado := public.registrar_reserva(
            v_id,
            v_version,
            gen_random_uuid(),
            v_item.tipo,
            v_item.proveedor,
            v_item.localizador,
            v_fecha,
            FALSE,
            NULL,
            'Reserva sintetica QA',
            v_item.valor,
            jsonb_build_array(
                jsonb_build_object(
                    'servicio_id',
                    v_item.servicio_id,
                    'solicitud_viajero_id',
                    v_viajero,
                    'asiento_asignado',
                    CASE
                        WHEN v_item.tipo = 'vuelo'
                        THEN '12A'
                        ELSE NULL
                    END
                )
            )
        );

        v_reserva := COALESCE(
            v_resultado->>'reserva_id',
            v_resultado->>'id'
        )::UUID;

        IF v_reserva IS NULL THEN
            RAISE EXCEPTION
                'QA05.03 FAIL: Reserva no registrada';
        END IF;

        v_version :=
            (v_resultado->>'version')::BIGINT;

        PERFORM set_config(
            'oval.qa.reserva_' || v_item.etiqueta,
            v_reserva::TEXT,
            true
        );

    END LOOP;

    IF v_resultado->>'estado' <> 'confirmada' THEN
        RAISE EXCEPTION
            'QA05.03 FAIL: Solicitud no confirmada';
    END IF;

    PERFORM set_config(
        'oval.qa.version',
        v_version::TEXT,
        true
    );

    RAISE NOTICE 'QA05.03 PASS';

END;
$$;

RESET ROLE;

-- =========================================
-- 3. VERIFICAR COMPRAS INICIALES
-- =========================================

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_total NUMERIC;
    v_cantidad INTEGER;
    v_compra UUID;
BEGIN

    SELECT count(*), sum(m.valor_cop)
    INTO v_cantidad, v_total
    FROM public.movimientos_costos m
    JOIN public.reservas r
      ON r.id = m.reserva_id
    WHERE r.solicitud_id = v_id
      AND m.tipo_movimiento = 'compra';

    IF v_cantidad <> 3
       OR v_total IS DISTINCT FROM 1350000
    THEN
        RAISE EXCEPTION
            'QA05.04 FAIL: Compras iniciales incorrectas';
    END IF;

    SELECT id
    INTO v_compra
    FROM public.movimientos_costos
    WHERE reserva_id =
        current_setting('oval.qa.reserva_hotel')::UUID
    AND tipo_movimiento = 'compra';

    PERFORM set_config(
        'oval.qa.compra_hotel',
        v_compra::TEXT,
        true
    );

    RAISE NOTICE 'QA05.04 PASS';

END;
$$;

-- =========================================
-- 4. CANCELACIONES Y MOVIMIENTOS
-- =========================================

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_version BIGINT :=
        current_setting('oval.qa.version')::BIGINT;
    v_reserva UUID :=
        current_setting('oval.qa.reserva_hotel')::UUID;
    v_compra UUID :=
        current_setting('oval.qa.compra_hotel')::UUID;
    v_hotel UUID :=
        current_setting('oval.qa.hotel')::UUID;
    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE;
    v_clave UUID := gen_random_uuid();
    v_s public.solicitudes%ROWTYPE;
    v_resultado JSONB;
    v_reintento JSONB;
    v_rechazado BOOLEAN;
BEGIN

    -- QA05.05: Cancelar reserva de hotel.

    SELECT *
    INTO v_s
    FROM public.cancelar_reserva(
        v_id,
        v_reserva,
        v_version,
        'Cancelacion de hotel QA'
    );

    IF v_s.estado <> 'en_gestion' THEN
        RAISE EXCEPTION
            'QA05.05 FAIL: Estado posterior incorrecto';
    END IF;

    v_version := v_s.version;

    RAISE NOTICE 'QA05.05 PASS';

    -- QA05.06: Registrar devolucion.

    v_resultado :=
        public.registrar_movimiento_financiero(
            v_reserva,
            v_version,
            v_clave,
            'devolucion',
            -200000,
            v_fecha,
            'Devolucion parcial QA',
            'REF-QA-DEV',
            v_compra
        );

    IF v_resultado->>'movimiento_id' IS NULL THEN
        RAISE EXCEPTION
            'QA05.06 FAIL: Devolucion no registrada';
    END IF;

    v_version :=
        (v_resultado->>'version')::BIGINT;

    RAISE NOTICE 'QA05.06 PASS';

    -- QA05.07: Idempotencia.

    v_reintento :=
        public.registrar_movimiento_financiero(
            v_reserva,
            v_version,
            v_clave,
            'devolucion',
            -200000,
            v_fecha,
            'Devolucion parcial QA',
            'REF-QA-DEV',
            v_compra
        );

    IF v_reintento->>'movimiento_id'
        IS DISTINCT FROM
        v_resultado->>'movimiento_id'
    OR COALESCE(
        (v_reintento->>'registro_existente')::BOOLEAN,
        FALSE
    ) IS NOT TRUE THEN

        RAISE EXCEPTION
            'QA05.07 FAIL: Idempotencia incorrecta';

    END IF;

    RAISE NOTICE 'QA05.07 PASS';

    -- QA05.08: Rechazar misma clave con otro valor.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.registrar_movimiento_financiero(
            v_reserva,
            v_version,
            v_clave,
            'devolucion',
            -100000,
            v_fecha,
            'Devolucion parcial QA',
            'REF-QA-DEV',
            v_compra
        );

    EXCEPTION
        WHEN SQLSTATE 'P0001' THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA05.08 FAIL: Clave reutilizada';
    END IF;

    RAISE NOTICE 'QA05.08 PASS';

    -- QA05.09: Rechazar devolucion positiva.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.registrar_movimiento_financiero(
            v_reserva,
            v_version,
            gen_random_uuid(),
            'devolucion',
            100000,
            v_fecha,
            'Devolucion invalida QA',
            NULL,
            v_compra
        );

    EXCEPTION
        WHEN SQLSTATE 'P0001'
          OR check_violation THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA05.09 FAIL: Devolucion positiva';
    END IF;

    RAISE NOTICE 'QA05.09 PASS';

    -- QA05.10: Penalidad positiva.

    v_resultado :=
        public.registrar_movimiento_financiero(
            v_reserva,
            v_version,
            gen_random_uuid(),
            'penalidad',
            80000,
            v_fecha,
            'Penalidad de cancelacion QA',
            'REF-QA-PEN',
            v_compra
        );

    IF v_resultado->>'movimiento_id' IS NULL THEN
        RAISE EXCEPTION
            'QA05.10 FAIL: Penalidad no registrada';
    END IF;

    v_version :=
        (v_resultado->>'version')::BIGINT;

    RAISE NOTICE 'QA05.10 PASS';

    -- QA05.11: Rechazar penalidad negativa.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.registrar_movimiento_financiero(
            v_reserva,
            v_version,
            gen_random_uuid(),
            'penalidad',
            -80000,
            v_fecha,
            'Penalidad invalida QA',
            NULL,
            v_compra
        );

    EXCEPTION
        WHEN SQLSTATE 'P0001'
          OR check_violation THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA05.11 FAIL: Penalidad negativa';
    END IF;

    RAISE NOTICE 'QA05.11 PASS';

    -- QA05.12: Cancelar servicio de hotel.

    SELECT *
    INTO v_s
    FROM public.cancelar_servicio(
        v_id,
        v_hotel,
        v_version,
        'Hotel ya no requerido QA'
    );

    IF v_s.estado <> 'confirmada' THEN
        RAISE EXCEPTION
            'QA05.12 FAIL: Confirmacion no recuperada';
    END IF;

    v_version := v_s.version;

    RAISE NOTICE 'QA05.12 PASS';

    -- QA05.13: Cancelacion total.

    SELECT *
    INTO v_s
    FROM public.cancelar_solicitud_administrativa(
        v_id,
        v_version,
        'Cancelacion integral QA'
    );

    IF v_s.estado <> 'cancelada' THEN
        RAISE EXCEPTION
            'QA05.13 FAIL: Solicitud no cancelada';
    END IF;

    v_version := v_s.version;

    RAISE NOTICE 'QA05.13 PASS';

    -- QA05.14: Ajuste posterior a cancelacion.

    v_resultado :=
        public.registrar_movimiento_financiero(
            v_reserva,
            v_version,
            gen_random_uuid(),
            'ajuste',
            50000,
            v_fecha,
            'Ajuste posterior QA',
            'REF-QA-AJU',
            v_compra
        );

    IF v_resultado->>'movimiento_id' IS NULL THEN
        RAISE EXCEPTION
            'QA05.14 FAIL: Ajuste no registrado';
    END IF;

    v_version :=
        (v_resultado->>'version')::BIGINT;

    PERFORM set_config(
        'oval.qa.version',
        v_version::TEXT,
        true
    );

    RAISE NOTICE 'QA05.14 PASS';

END;
$$;

-- =========================================
-- 5. REPORTE FINANCIERO
-- =========================================

DO $$
DECLARE
    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE;
    v_proyecto UUID :=
        current_setting('oval.qa.proyecto')::UUID;
    v_r RECORD;
BEGIN

    SELECT *
    INTO v_r
    FROM public.resumen_costos_proyectos(
        v_fecha,
        v_fecha,
        v_proyecto,
        NULL,
        'movimiento'
    );

    -- QA05.15: Compras.

    IF v_r.compras_cop
        IS DISTINCT FROM 1350000 THEN

        RAISE EXCEPTION
            'QA05.15 FAIL: Total compras incorrecto';

    END IF;

    RAISE NOTICE 'QA05.15 PASS';

    -- QA05.16: Movimientos financieros.

    IF abs(v_r.devoluciones_cop)
        IS DISTINCT FROM 200000

    OR v_r.penalidades_cop
        IS DISTINCT FROM 80000

    OR v_r.ajustes_cop
        IS DISTINCT FROM 50000 THEN

        RAISE EXCEPTION
            'QA05.16 FAIL: Movimientos incorrectos';

    END IF;

    RAISE NOTICE 'QA05.16 PASS';

    -- QA05.17: Costo neto.

    IF v_r.costo_neto_cop
        IS DISTINCT FROM 1280000 THEN

        RAISE EXCEPTION
            'QA05.17 FAIL: Costo neto incorrecto: %',
            v_r.costo_neto_cop;

    END IF;

    RAISE NOTICE 'QA05.17 PASS';

    -- QA05.18: Cantidades.

    IF v_r.cantidad_reservas
        IS DISTINCT FROM 3

    OR v_r.cantidad_movimientos
        IS DISTINCT FROM 6

    OR v_r.cantidad_solicitudes
        IS DISTINCT FROM 1 THEN

        RAISE EXCEPTION
            'QA05.18 FAIL: Cantidades incorrectas';

    END IF;

    RAISE NOTICE 'QA05.18 PASS';

END;
$$;

RESET ROLE;

-- =========================================
-- 6. INTEGRIDAD Y TRAZABILIDAD
-- =========================================

DO $$
DECLARE
    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;
    v_consultor UUID :=
        current_setting('oval.qa.consultor')::UUID;
BEGIN

    -- QA05.19: Todas las reservas canceladas.

    IF (
        SELECT count(*)
        FROM public.reservas
        WHERE solicitud_id = v_id
    ) <> 3

    OR EXISTS (
        SELECT 1
        FROM public.reservas
        WHERE solicitud_id = v_id
          AND NOT cancelada
    ) THEN

        RAISE EXCEPTION
            'QA05.19 FAIL: Reservas activas';

    END IF;

    RAISE NOTICE 'QA05.19 PASS';

    -- QA05.20: Todos los servicios cancelados.

    IF (
        SELECT count(*)
        FROM public.servicios
        WHERE solicitud_id = v_id
    ) <> 3

    OR EXISTS (
        SELECT 1
        FROM public.servicios
        WHERE solicitud_id = v_id
          AND NOT cancelado
    ) THEN

        RAISE EXCEPTION
            'QA05.20 FAIL: Servicios activos';

    END IF;

    RAISE NOTICE 'QA05.20 PASS';

    -- QA05.21: Historial completo.

    IF (
        SELECT count(*)
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_id
          AND evento = 'movimiento_financiero'
    ) <> 3

    OR (
        SELECT count(*)
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_id
          AND evento = 'reserva_cancelada'
    ) <> 3

    OR (
        SELECT count(*)
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_id
          AND evento = 'servicio_cancelado'
    ) <> 3

    OR (
        SELECT count(*)
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_id
          AND evento = 'cancelacion'
    ) <> 1 THEN

        RAISE EXCEPTION
            'QA05.21 FAIL: Historial incompleto';

    END IF;

    RAISE NOTICE 'QA05.21 PASS';

    -- QA05.22: Notificacion al solicitante.

    IF NOT EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE solicitud_id = v_id
          AND destinatario_id = v_consultor
          AND tipo = 'solicitud_cancelada'
    ) THEN

        RAISE EXCEPTION
            'QA05.22 FAIL: Notificacion inexistente';

    END IF;

    RAISE NOTICE 'QA05.22 PASS';

END;
$$;

-- =========================================
-- 7. SEGURIDAD FINANCIERA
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
    v_rechazado BOOLEAN := FALSE;
BEGIN

    -- QA05.23: Consultor no puede registrar costos.

    BEGIN

        PERFORM public.registrar_movimiento_financiero(
            current_setting('oval.qa.reserva_hotel')::UUID,
            current_setting('oval.qa.version')::BIGINT,
            gen_random_uuid(),
            'ajuste',
            10000,
            timezone('America/Bogota', now())::DATE,
            'Operacion no autorizada QA',
            NULL,
            current_setting('oval.qa.compra_hotel')::UUID
        );

    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN

        RAISE EXCEPTION
            'QA05.23 FAIL: Consultor registra costos';

    END IF;

    RAISE NOTICE 'QA05.23 PASS';

END;
$$;

RESET ROLE;

-- =========================================
-- 8. RESULTADO FINAL
-- =========================================

SELECT
    'QA-05' AS bloque,
    'PASS' AS resultado,
    23 AS comprobaciones_superadas,
    1350000 AS compras_cop,
    -200000 AS devoluciones_cop,
    80000 AS penalidades_cop,
    50000 AS ajustes_cop,
    1280000 AS costo_neto_esperado_cop;

ROLLBACK;