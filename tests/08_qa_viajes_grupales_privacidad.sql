BEGIN;

-- OVAL TRAVEL
-- QA-06: Viajes grupales y privacidad.
-- Datos sinteticos. Reversion completa al finalizar.

-- =========================================
-- 1. CONTEXTO DE USUARIOS
-- =========================================

SELECT set_config('oval.qa.solicitante', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config('oval.qa.usuario_a', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'consultor02@oval-travel.example';

SELECT set_config('oval.qa.usuario_b', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'consultor03@oval-travel.example';

SELECT set_config('oval.qa.gestor', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

SELECT set_config('oval.qa.empleado_a', id::TEXT, TRUE)
FROM public.empleados
WHERE correo = 'consultor02@oval-travel.example';

SELECT set_config('oval.qa.empleado_b', id::TEXT, TRUE)
FROM public.empleados
WHERE correo = 'consultor03@oval-travel.example';

SELECT set_config('oval.qa.proyecto', id::TEXT, TRUE)
FROM public.proyectos
WHERE codigo = 'QA-002';

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.solicitante'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.solicitante'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

-- =========================================
-- 2. CREAR VIAJE GRUPAL
-- =========================================

DO $$
DECLARE

    v_a UUID :=
        current_setting('oval.qa.empleado_a')::UUID;

    v_b UUID :=
        current_setting('oval.qa.empleado_b')::UUID;

    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE + 20;

    v_vuelo UUID := gen_random_uuid();

    v_hotel_a UUID := gen_random_uuid();

    v_hotel_b UUID := gen_random_uuid();

    v_viajeros JSONB;

    v_servicios JSONB;

    v_solicitud public.solicitudes%ROWTYPE;

    v_ajena public.solicitudes%ROWTYPE;

BEGIN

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
            'ciudad_destino', 'Cali',
            'pais_origen', 'Colombia',
            'pais_destino', 'Colombia',
            'aeropuerto_origen', 'BOG',
            'aeropuerto_destino', 'CLO',
            'aerolinea', 'Aerolinea QA',
            'numero_vuelo', 'QA601',
            'fecha_inicio', v_fecha,
            'fecha_fin', v_fecha,
            'hora_inicio', '08:00',
            'hora_fin', '09:05',
            'zona_horaria_inicio', 'America/Bogota',
            'zona_horaria_fin', 'America/Bogota',
            'viajeros', jsonb_build_array(

                jsonb_build_object(
                    'empleado_id', v_a,
                    'equipaje_mochila', TRUE,
                    'equipaje_10kg', FALSE,
                    'equipaje_15kg', FALSE,
                    'equipaje_23kg', TRUE,
                    'preferencia_asiento', 'pasillo'
                ),

                jsonb_build_object(
                    'empleado_id', v_b,
                    'equipaje_mochila', TRUE,
                    'equipaje_10kg', TRUE,
                    'equipaje_15kg', FALSE,
                    'equipaje_23kg', FALSE,
                    'preferencia_asiento', 'ventana'
                )

            )
        ),

        jsonb_build_object(
            'id', v_hotel_a,
            'tipo', 'hotel',
            'orden', 2,
            'ciudad_destino', 'Cali',
            'pais_destino', 'Colombia',
            'nombre_hotel', 'Hotel QA A',
            'direccion_hotel', 'Direccion ficticia A',
            'fecha_inicio', v_fecha,
            'fecha_fin', v_fecha + 2,
            'tipo_habitacion', 'individual',
            'cantidad_habitaciones', 1,
            'viajeros', jsonb_build_array(
                jsonb_build_object('empleado_id', v_a)
            )
        ),

        jsonb_build_object(
            'id', v_hotel_b,
            'tipo', 'hotel',
            'orden', 3,
            'ciudad_destino', 'Cali',
            'pais_destino', 'Colombia',
            'nombre_hotel', 'Hotel QA B',
            'direccion_hotel', 'Direccion ficticia B',
            'fecha_inicio', v_fecha,
            'fecha_fin', v_fecha + 2,
            'tipo_habitacion', 'individual',
            'cantidad_habitaciones', 1,
            'viajeros', jsonb_build_array(
                jsonb_build_object('empleado_id', v_b)
            )
        )

    );

    v_solicitud := public.crear_borrador(
        gen_random_uuid(),
        current_setting('oval.qa.proyecto')::UUID,
        'solo_ida'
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

    -- QA-06.01

    IF v_solicitud.estado
        IS DISTINCT FROM 'pendiente'
    THEN
        RAISE EXCEPTION
            'QA-06.01 FAIL: Envio grupal';
    END IF;

    PERFORM set_config(
        'oval.qa.solicitud',
        v_solicitud.id::TEXT, TRUE
    );

    PERFORM set_config(
        'oval.qa.version',
        v_solicitud.version::TEXT, TRUE
    );

    PERFORM set_config(
        'oval.qa.vuelo', v_vuelo::TEXT, TRUE
    );

    PERFORM set_config(
        'oval.qa.hotel_a', v_hotel_a::TEXT, TRUE
    );

    PERFORM set_config(
        'oval.qa.hotel_b', v_hotel_b::TEXT, TRUE
    );

    -- Solicitud independiente para probar
    -- acceso de un consultor no participante.

    v_ajena := public.crear_borrador(
        gen_random_uuid(),
        current_setting('oval.qa.proyecto')::UUID,
        'solo_ida'
    );

    PERFORM set_config(
        'oval.qa.solicitud_ajena',
        v_ajena.id::TEXT, TRUE
    );

    RAISE NOTICE 'QA-06.01 PASS';

END;
$$;

-- =========================================
-- 3. VALIDACIONES INTERNAS DEL ITINERARIO
-- =========================================

RESET ROLE;

SELECT set_config('oval.qa.viajero_a', id::TEXT, TRUE)
FROM public.solicitud_viajeros
WHERE solicitud_id =
    current_setting('oval.qa.solicitud')::UUID
AND empleado_id =
    current_setting('oval.qa.empleado_a')::UUID;

SELECT set_config('oval.qa.viajero_b', id::TEXT, TRUE)
FROM public.solicitud_viajeros
WHERE solicitud_id =
    current_setting('oval.qa.solicitud')::UUID
AND empleado_id =
    current_setting('oval.qa.empleado_b')::UUID;

DO $$
DECLARE

    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;

BEGIN

    -- QA-06.02
    -- Solicitante excluido de los viajeros.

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
            'QA-06.02 FAIL: Viajeros incorrectos';
    END IF;

    -- QA-06.03
    -- Tres servicios, cuatro asignaciones.

    IF (
        SELECT count(*)
        FROM public.servicios
        WHERE solicitud_id = v_id
    ) <> 3

    OR (
        SELECT count(*)
        FROM public.servicio_viajeros
        WHERE solicitud_id = v_id
    ) <> 4

    THEN
        RAISE EXCEPTION
            'QA-06.03 FAIL: Asignaciones grupales';
    END IF;

    -- QA-06.04
    -- Equipaje y preferencias independientes.

    IF NOT EXISTS (
        SELECT 1
        FROM public.servicio_viajeros
        WHERE servicio_id =
            current_setting('oval.qa.vuelo')::UUID
        AND solicitud_viajero_id =
            current_setting('oval.qa.viajero_a')::UUID
        AND equipaje_mochila
        AND equipaje_23kg
        AND NOT equipaje_10kg
        AND NOT equipaje_15kg
        AND preferencia_asiento = 'pasillo'
    )

    OR NOT EXISTS (
        SELECT 1
        FROM public.servicio_viajeros
        WHERE servicio_id =
            current_setting('oval.qa.vuelo')::UUID
        AND solicitud_viajero_id =
            current_setting('oval.qa.viajero_b')::UUID
        AND equipaje_mochila
        AND equipaje_10kg
        AND NOT equipaje_23kg
        AND NOT equipaje_15kg
        AND preferencia_asiento = 'ventana'
    )

    THEN
        RAISE EXCEPTION
            'QA-06.04 FAIL: Preferencias individuales';
    END IF;

    RAISE NOTICE 'QA-06.02 a QA-06.04 PASS';

END;
$$;

-- =========================================
-- 4. GESTION DE RESERVAS GRUPALES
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

    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;

    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE;

    v_solicitud public.solicitudes%ROWTYPE;

    v_resultado JSONB;

    v_detalle JSONB;

    v_adjunto JSONB;

    v_version BIGINT;

    v_progreso RECORD;

BEGIN

    v_solicitud := public.tomar_solicitud(
        v_id,
        current_setting('oval.qa.version')::BIGINT
    );

    v_version := v_solicitud.version;

    -- QA-06.05
    -- Una reserva de vuelo para dos viajeros.

    v_resultado := public.registrar_reserva(
        v_id,
        v_version,
        gen_random_uuid(),
        'vuelo',
        'Aerolinea QA',
        'QA-PNR-COMPARTIDO',
        v_fecha,
        TRUE,
        'Instrucciones privadas QA',
        'OBS-ADMIN-QA',
        900000,
        jsonb_build_array(

            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.vuelo'),
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_a'),
                'asiento_asignado', '12C'
            ),

            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.vuelo'),
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_b'),
                'asiento_asignado', '12A'
            )

        )
    );

    IF v_resultado->>'estado'
        IS DISTINCT FROM 'en_gestion'
    THEN
        RAISE EXCEPTION
            'QA-06.05 FAIL: Confirmacion anticipada';
    END IF;

    PERFORM set_config(
        'oval.qa.reserva_vuelo',
        v_resultado->>'reserva_id',
        TRUE
    );

    v_version :=
        (v_resultado->>'version')::BIGINT;

    -- QA-06.06
    -- Primer servicio cubierto de tres.

    SELECT * INTO v_progreso
    FROM public.progreso_solicitud(v_id);

    IF v_progreso.total_servicios <> 3
        OR v_progreso.servicios_gestionados <> 1
        OR v_progreso.servicios_pendientes <> 2
    THEN
        RAISE EXCEPTION
            'QA-06.06 FAIL: Progreso inicial';
    END IF;

    -- QA-06.07
    -- Hotel exclusivo del viajero A.

    v_resultado := public.registrar_reserva(
        v_id,
        v_version,
        gen_random_uuid(),
        'hotel',
        'Hotel QA A',
        'QA-HOTEL-A',
        v_fecha,
        FALSE,
        NULL,
        'OBS-HOTEL-A',
        350000,
        jsonb_build_array(
            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.hotel_a'),
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_a')
            )
        )
    );

    IF v_resultado->>'estado'
        IS DISTINCT FROM 'en_gestion'
    THEN
        RAISE EXCEPTION
            'QA-06.07 FAIL: Confirmacion anticipada';
    END IF;

    v_version :=
        (v_resultado->>'version')::BIGINT;

    -- QA-06.08
    -- Dos servicios cubiertos de tres.

    SELECT * INTO v_progreso
    FROM public.progreso_solicitud(v_id);

    IF v_progreso.servicios_gestionados <> 2
        OR v_progreso.servicios_pendientes <> 1
    THEN
        RAISE EXCEPTION
            'QA-06.08 FAIL: Progreso intermedio';
    END IF;

    -- QA-06.09
    -- Hotel exclusivo del viajero B.

    v_resultado := public.registrar_reserva(
        v_id,
        v_version,
        gen_random_uuid(),
        'hotel',
        'Hotel QA B',
        'QA-HOTEL-B',
        v_fecha,
        FALSE,
        NULL,
        'OBS-HOTEL-B',
        400000,
        jsonb_build_array(
            jsonb_build_object(
                'servicio_id',
                    current_setting('oval.qa.hotel_b'),
                'solicitud_viajero_id',
                    current_setting('oval.qa.viajero_b')
            )
        )
    );

    IF v_resultado->>'estado'
        IS DISTINCT FROM 'confirmada'
    THEN
        RAISE EXCEPTION
            'QA-06.09 FAIL: Confirmacion grupal';
    END IF;

    -- QA-06.10
    -- Cobertura completa.

    SELECT * INTO v_progreso
    FROM public.progreso_solicitud(v_id);

    IF v_progreso.servicios_gestionados <> 3
        OR v_progreso.servicios_pendientes <> 0
        OR v_progreso.porcentaje <> 100
    THEN
        RAISE EXCEPTION
            'QA-06.10 FAIL: Cobertura final';
    END IF;

    -- QA-06.11
    -- Gestor tiene acceso completo.

    v_detalle := public.detalle_solicitud(v_id);

    IF jsonb_array_length(v_detalle->'viajeros') <> 2
        OR jsonb_array_length(v_detalle->'reservas') <> 3
        OR jsonb_array_length(v_detalle->'servicios') <> 3
        OR NOT EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                v_detalle->'reservas'
            ) r
            WHERE r->>'localizador' =
                'QA-PNR-COMPARTIDO'
        )
    THEN
        RAISE EXCEPTION
            'QA-06.11 FAIL: Visibilidad administrativa';
    END IF;

    -- QA-06.12
    -- Preparacion autorizada de PDF.

    v_adjunto := public.preparar_adjunto_reserva(
        current_setting('oval.qa.reserva_vuelo')::UUID,
        'reserva-qa.pdf',
        1024
    );

    IF v_adjunto->>'bucket'
        IS DISTINCT FROM 'reservas-privadas'

        OR v_adjunto->>'estado'
            IS DISTINCT FROM 'pendiente'

        OR v_adjunto->>'ruta_storage' IS NULL
    THEN
        RAISE EXCEPTION
            'QA-06.12 FAIL: Preparacion de PDF';
    END IF;

    PERFORM set_config(
        'oval.qa.ruta_pdf',
        v_adjunto->>'ruta_storage',
        TRUE
    );

    RAISE NOTICE 'QA-06.05 a QA-06.12 PASS';

END;
$$;

-- =========================================
-- 5. INTEGRIDAD FINANCIERA Y NOTIFICACIONES
-- =========================================

RESET ROLE;

DO $$
DECLARE

    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;

    v_reserva UUID :=
        current_setting('oval.qa.reserva_vuelo')::UUID;

BEGIN

    -- QA-06.13
    -- Una reserva compartida, dos asignaciones.

    IF (
        SELECT count(*)
        FROM public.reserva_servicio_viajeros
        WHERE reserva_id = v_reserva
    ) <> 2

    OR (
        SELECT count(*)
        FROM public.reserva_servicios
        WHERE reserva_id = v_reserva
    ) <> 1

    THEN
        RAISE EXCEPTION
            'QA-06.13 FAIL: Reserva compartida';
    END IF;

    -- QA-06.14
    -- Compra compartida contabilizada una sola vez.

    IF (
        SELECT count(*)
        FROM public.movimientos_costos
        WHERE reserva_id = v_reserva
        AND tipo_movimiento = 'compra'
    ) <> 1

    OR (
        SELECT sum(valor_cop)
        FROM public.movimientos_costos
        WHERE reserva_id = v_reserva
    ) IS DISTINCT FROM 900000::NUMERIC

    THEN
        RAISE EXCEPTION
            'QA-06.14 FAIL: Duplicacion financiera';
    END IF;

    -- QA-06.15
    -- Costo total del viaje.

    IF (
        SELECT sum(m.valor_cop)
        FROM public.movimientos_costos m
        JOIN public.reservas r
            ON r.id = m.reserva_id
        WHERE r.solicitud_id = v_id
    ) IS DISTINCT FROM 1650000::NUMERIC

    THEN
        RAISE EXCEPTION
            'QA-06.15 FAIL: Costo grupal';
    END IF;

    -- QA-06.16
    -- Confirmacion registrada una sola vez.

    IF (
        SELECT count(*)
        FROM public.historial_solicitudes
        WHERE solicitud_id = v_id
        AND evento = 'confirmacion'
    ) <> 1
    THEN
        RAISE EXCEPTION
            'QA-06.16 FAIL: Historial de confirmacion';
    END IF;

    -- QA-06.17
    -- Notificacion al solicitante.

    IF (
        SELECT count(*)
        FROM public.notificaciones
        WHERE solicitud_id = v_id
        AND tipo = 'solicitud_confirmada'
        AND destinatario_id =
            current_setting('oval.qa.solicitante')::UUID
    ) <> 1
    THEN
        RAISE EXCEPTION
            'QA-06.17 FAIL: Notificacion al solicitante';
    END IF;

    RAISE NOTICE 'QA-06.13 a QA-06.17 PASS';

END;
$$;

-- =========================================
-- 6. PRIVACIDAD DEL VIAJERO A
-- =========================================

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.usuario_a'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.usuario_a'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;

    v_detalle JSONB;

    v_reservas JSONB;

    v_rechazado BOOLEAN;

BEGIN

    v_detalle := public.detalle_solicitud(v_id);

    v_reservas := public.listar_mis_reservas(v_id);

    -- QA-06.18
    -- Solo identidad y asignaciones propias.

    IF jsonb_array_length(v_detalle->'viajeros') <> 1
        OR jsonb_array_length(v_detalle->'asignaciones') <> 2
        OR (v_detalle->'viajeros'->0->>'empleado_id')
            IS DISTINCT FROM
                current_setting('oval.qa.empleado_a')

        OR EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                v_detalle->'asignaciones'
            ) a
            WHERE a->>'empleado_id'
                IS DISTINCT FROM
                    current_setting('oval.qa.empleado_a')
        )
    THEN
        RAISE EXCEPTION
            'QA-06.18 FAIL: Identidad de terceros visible';
    END IF;

    -- QA-06.19
    -- Solo vuelo y hotel propios.

    IF jsonb_array_length(v_detalle->'servicios') <> 2

        OR jsonb_array_length(v_reservas) <> 2

        OR EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                v_detalle->'servicios'
            ) s
            WHERE s->>'nombre_hotel' = 'Hotel QA B'
        )
    THEN
        RAISE EXCEPTION
            'QA-06.19 FAIL: Servicios ajenos visibles';
    END IF;

    -- QA-06.20
    -- Localizador compartido protegido.

    IF NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(v_reservas) r
        WHERE r->>'tipo' = 'vuelo'
        AND (r->>'reserva_compartida')::BOOLEAN
        AND r->>'localizador' IS NULL
        AND r->'servicios'->0->>'asiento_asignado' = '12C'
    )
    THEN
        RAISE EXCEPTION
            'QA-06.20 FAIL: Privacidad de vuelo';
    END IF;

    -- QA-06.21
    -- Localizador individual disponible.

    IF NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(v_reservas) r
        WHERE r->>'tipo' = 'hotel'
        AND r->>'localizador' = 'QA-HOTEL-A'
        AND NOT (r->>'reserva_compartida')::BOOLEAN
    )
    THEN
        RAISE EXCEPTION
            'QA-06.21 FAIL: Reserva individual';
    END IF;

    -- QA-06.22
    -- Sin informacion administrativa.

    IF jsonb_array_length(v_detalle->'reservas') <> 0

        OR v_reservas::TEXT LIKE '%OBS-ADMIN-QA%'

        OR v_reservas::TEXT LIKE '%QA-PNR-COMPARTIDO%'

        OR EXISTS (
            SELECT 1
            FROM jsonb_array_elements(v_reservas) r
            WHERE r ?| ARRAY[
                'valor_cop',
                'costo_neto_cop',
                'tarifa_corporativa',
                'observaciones_administrativas'
            ]
        )

    THEN
        RAISE EXCEPTION
            'QA-06.22 FAIL: Informacion administrativa';
    END IF;

    -- QA-06.23
    -- Consultor no puede preparar PDF.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.preparar_adjunto_reserva(
            current_setting('oval.qa.reserva_vuelo')::UUID,
            'no-autorizado.pdf',
            1024
        );

    EXCEPTION WHEN insufficient_privilege THEN

        v_rechazado := TRUE;

    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-06.23 FAIL: Carga de PDF autorizada';
    END IF;

    -- QA-06.24
    -- Consultor no puede listar adjuntos privados.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.listar_adjuntos_reserva(
            current_setting('oval.qa.reserva_vuelo')::UUID
        );

    EXCEPTION WHEN insufficient_privilege THEN

        v_rechazado := TRUE;

    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-06.24 FAIL: Adjuntos privados visibles';
    END IF;

    -- QA-06.25
    -- Solicitud ajena no disponible.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.detalle_solicitud(
            current_setting('oval.qa.solicitud_ajena')::UUID
        );

    EXCEPTION WHEN insufficient_privilege THEN

        v_rechazado := TRUE;

    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-06.25 FAIL: Solicitud ajena visible';
    END IF;

    RAISE NOTICE 'QA-06.18 a QA-06.25 PASS';

END;
$$;

-- =========================================
-- 7. PRIVACIDAD DEL VIAJERO B
-- =========================================

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.usuario_b'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.usuario_b'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;

    v_detalle JSONB;

    v_reservas JSONB;

BEGIN

    v_detalle := public.detalle_solicitud(v_id);

    v_reservas := public.listar_mis_reservas(v_id);

    -- QA-06.26
    -- Identidad y servicios propios.

    IF jsonb_array_length(v_detalle->'viajeros') <> 1

        OR jsonb_array_length(v_detalle->'servicios') <> 2

        OR jsonb_array_length(v_reservas) <> 2

        OR v_detalle->'viajeros'->0->>'empleado_id'
            IS DISTINCT FROM
                current_setting('oval.qa.empleado_b')

        OR v_reservas::TEXT LIKE '%QA-HOTEL-A%'

        OR v_reservas::TEXT LIKE '%QA-PNR-COMPARTIDO%'

    THEN
        RAISE EXCEPTION
            'QA-06.26 FAIL: Privacidad del viajero B';
    END IF;

    -- QA-06.27
    -- Asiento y equipaje propios.

    IF NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(v_reservas) r
        WHERE r->>'tipo' = 'vuelo'
        AND r->>'localizador' IS NULL
        AND r->'servicios'->0->>'asiento_asignado' = '12A'
        AND (
            r->'servicios'->0->>'equipaje_10kg'
        )::BOOLEAN
        AND NOT (
            r->'servicios'->0->>'equipaje_23kg'
        )::BOOLEAN
    )
    THEN
        RAISE EXCEPTION
            'QA-06.27 FAIL: Preferencias del viajero B';
    END IF;

    -- QA-06.28
    -- Reserva individual propia.

    IF NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(v_reservas) r
        WHERE r->>'tipo' = 'hotel'
        AND r->>'localizador' = 'QA-HOTEL-B'
    )
    THEN
        RAISE EXCEPTION
            'QA-06.28 FAIL: Hotel del viajero B';
    END IF;

    RAISE NOTICE 'QA-06.26 a QA-06.28 PASS';

END;
$$;

-- =========================================
-- 8. SOLICITANTE QUE NO VIAJA
-- =========================================

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.solicitante'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.solicitante'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_id UUID :=
        current_setting('oval.qa.solicitud')::UUID;

    v_detalle JSONB;

    v_reservas JSONB;

BEGIN

    v_detalle := public.detalle_solicitud(v_id);

    v_reservas := public.listar_mis_reservas(v_id);

    -- QA-06.29
    -- Solicitante conserva acceso al itinerario.

    IF (v_detalle->>'soy_solicitante')::BOOLEAN
        IS DISTINCT FROM TRUE

        OR jsonb_array_length(v_detalle->'viajeros') <> 2

        OR jsonb_array_length(v_detalle->'servicios') <> 3

        OR v_detalle->>'estado'
            IS DISTINCT FROM 'confirmada'

    THEN
        RAISE EXCEPTION
            'QA-06.29 FAIL: Visibilidad del solicitante';
    END IF;

    -- QA-06.30
    -- Sin reservas personales ni datos administrativos.

    IF jsonb_array_length(v_reservas) <> 0

        OR jsonb_array_length(v_detalle->'reservas') <> 0

        OR (v_detalle->>'puedo_gestionar')::BOOLEAN
            IS DISTINCT FROM FALSE

        OR (v_detalle->>'puedo_editar')::BOOLEAN
            IS DISTINCT FROM FALSE

        OR v_detalle::TEXT LIKE '%QA-PNR-COMPARTIDO%'

    THEN
        RAISE EXCEPTION
            'QA-06.30 FAIL: Privacidad del solicitante';
    END IF;

    RAISE NOTICE 'QA-06.29 a QA-06.30 PASS';

END;
$$;

-- =========================================
-- 9. RESULTADOS
-- =========================================

RESET ROLE;

SELECT
    'QA-06' AS bloque,
    'PASS' AS resultado,
    30 AS pruebas_superadas,
    1650000 AS costo_neto_esperado_cop,
    'Viajes grupales y privacidad' AS descripcion;

ROLLBACK;