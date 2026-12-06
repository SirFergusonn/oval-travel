BEGIN;

-- OVAL TRAVEL
-- QA-02B: Itinerarios, asignaciones y envio.
-- Datos sinteticos. Cambios revertidos al finalizar.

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

-- =========================================
-- 2. CONSTRUIR ITINERARIO
-- =========================================

DO $$
DECLARE

    v_empleado UUID :=
        current_setting('oval.qa.empleado')::UUID;

    v_proyecto UUID :=
        current_setting('oval.qa.proyecto')::UUID;

    v_fecha DATE :=
        (now() AT TIME ZONE 'America/Bogota')::DATE + 15;

    v_regreso DATE := v_fecha + 2;

    v_vuelo_ida UUID := gen_random_uuid();

    v_vuelo_regreso UUID := gen_random_uuid();

    v_hotel UUID := gen_random_uuid();

    v_traslado_ida UUID := gen_random_uuid();

    v_traslado_regreso UUID := gen_random_uuid();

    v_viajeros JSONB;

    v_servicios JSONB;

    v_solicitud public.solicitudes%ROWTYPE;

    v_guardada public.solicitudes%ROWTYPE;

    v_enviada public.solicitudes%ROWTYPE;

    v_editada public.solicitudes%ROWTYPE;

    v_duplicada public.solicitudes%ROWTYPE;

    v_rechazado BOOLEAN;

BEGIN

    -- Viajero de la solicitud.

    v_viajeros := jsonb_build_array(

        jsonb_build_object(

            'empleado_id', v_empleado,

            'observaciones', 'Viajero QA'

        )

    );

    -- Itinerario completo.

    v_servicios := jsonb_build_array(

        -- VUELO DE IDA

        jsonb_build_object(

            'id', v_vuelo_ida,

            'tipo', 'vuelo',

            'ciudad_origen', 'Bogota',

            'ciudad_destino', 'Medellin',

            'pais_origen', 'Colombia',

            'pais_destino', 'Colombia',

            'aeropuerto_origen', 'BOG',

            'aeropuerto_destino', 'MDE',

            'fecha_inicio', v_fecha,

            'fecha_fin', v_fecha,

            'hora_inicio', '07:30',

            'hora_fin', '08:35',

            'zona_horaria_inicio', 'America/Bogota',

            'zona_horaria_fin', 'America/Bogota',

            'viajeros', jsonb_build_array(

                jsonb_build_object(

                    'empleado_id', v_empleado,

                    'equipaje_mochila', TRUE,

                    'equipaje_10kg', FALSE,

                    'equipaje_15kg', FALSE,

                    'equipaje_23kg', TRUE,

                    'preferencia_asiento', 'pasillo'

                )

            )

        ),

        -- TRASLADO DESDE EL AEROPUERTO

        jsonb_build_object(

            'id', v_traslado_ida,

            'tipo', 'traslado',

            'ciudad_origen', 'Rionegro',

            'ciudad_destino', 'Medellin',

            'fecha_inicio', v_fecha,

            'hora_inicio', '09:00',

            'zona_horaria_inicio', 'America/Bogota',

            'sentido_traslado', 'desde_aeropuerto',

            'direccion_recogida', 'Aeropuerto MDE',

            'direccion_destino', 'Hotel QA Medellin',

            'tipo_transporte', 'transporte_autorizado',

            'viajeros', jsonb_build_array(

                jsonb_build_object(

                    'empleado_id', v_empleado

                )

            )

        ),

        -- HOTEL

        jsonb_build_object(

            'id', v_hotel,

            'tipo', 'hotel',

            'ciudad_destino', 'Medellin',

            'pais_destino', 'Colombia',

            'fecha_inicio', v_fecha,

            'fecha_fin', v_regreso,

            'nombre_hotel', 'Hotel QA Medellin',

            'tipo_habitacion', 'individual',

            'cantidad_habitaciones', 1,

            'servicios_hotel', 'Desayuno',

            'viajeros', jsonb_build_array(

                jsonb_build_object(

                    'empleado_id', v_empleado

                )

            )

        ),

        -- TRASLADO HACIA EL AEROPUERTO

        jsonb_build_object(

            'id', v_traslado_regreso,

            'tipo', 'traslado',

            'ciudad_origen', 'Medellin',

            'ciudad_destino', 'Rionegro',

            'fecha_inicio', v_regreso,

            'hora_inicio', '15:00',

            'zona_horaria_inicio', 'America/Bogota',

            'sentido_traslado', 'hacia_aeropuerto',

            'direccion_recogida', 'Hotel QA Medellin',

            'direccion_destino', 'Aeropuerto MDE',

            'tipo_transporte', 'uber_taxi',

            'viajeros', jsonb_build_array(

                jsonb_build_object(

                    'empleado_id', v_empleado

                )

            )

        ),

        -- VUELO DE REGRESO
        -- Hereda las preferencias del perfil.

        jsonb_build_object(

            'id', v_vuelo_regreso,

            'tipo', 'vuelo',

            'ciudad_origen', 'Medellin',

            'ciudad_destino', 'Bogota',

            'pais_origen', 'Colombia',

            'pais_destino', 'Colombia',

            'aeropuerto_origen', 'MDE',

            'aeropuerto_destino', 'BOG',

            'fecha_inicio', v_regreso,

            'fecha_fin', v_regreso,

            'hora_inicio', '18:00',

            'hora_fin', '19:05',

            'zona_horaria_inicio', 'America/Bogota',

            'zona_horaria_fin', 'America/Bogota',

            'viajeros', jsonb_build_array(

                jsonb_build_object(

                    'empleado_id', v_empleado

                )

            )

        )

    );

    -- =====================================
    -- QA-02B.01: CREAR BORRADOR
    -- =====================================

    v_solicitud := public.crear_borrador(

        gen_random_uuid(),

        v_proyecto,

        'ida_vuelta'

    );

    IF v_solicitud.id IS NULL

       OR v_solicitud.estado
          IS DISTINCT FROM 'borrador'

    THEN

        RAISE EXCEPTION
            'QA-02B.01 FAIL: Borrador no creado';

    END IF;

    RAISE NOTICE
        'QA-02B.01 PASS: Borrador creado';

    -- =====================================
    -- QA-02B.02: GUARDAR ITINERARIO
    -- =====================================

    v_guardada := public.guardar_itinerario(

        v_solicitud.id,

        v_solicitud.version,

        v_viajeros,

        v_servicios

    );

    IF v_guardada.id
       IS DISTINCT FROM v_solicitud.id

       OR v_guardada.version IS NULL

       OR v_guardada.version <= v_solicitud.version

    THEN

        RAISE EXCEPTION
            'QA-02B.02 FAIL: Itinerario no guardado';

    END IF;

    RAISE NOTICE
        'QA-02B.02 PASS: Itinerario guardado';

    -- =====================================
    -- QA-02B.03: ENVIAR SOLICITUD
    -- =====================================

    v_enviada := public.enviar_solicitud(

        v_guardada.id,

        v_guardada.version

    );

    IF v_enviada.estado
       IS DISTINCT FROM 'pendiente'

       OR v_enviada.enviada_at IS NULL

    THEN

        RAISE EXCEPTION
            'QA-02B.03 FAIL: Solicitud no enviada';

    END IF;

    RAISE NOTICE
        'QA-02B.03 PASS: Solicitud enviada';

    -- =====================================
    -- QA-02B.04: EDITAR SOLICITUD PENDIENTE
    -- =====================================

    v_editada := public.editar_solicitud_pendiente(

        v_enviada.id,

        v_enviada.version,

        v_proyecto,

        'ida_vuelta',

        'QA - Solicitud pendiente editada',

        v_viajeros,

        v_servicios

    );

    IF v_editada.estado
       IS DISTINCT FROM 'pendiente'

       OR v_editada.comentarios
          IS DISTINCT FROM
          'QA - Solicitud pendiente editada'

       OR v_editada.version IS NULL

       OR v_editada.version <= v_enviada.version

    THEN

        RAISE EXCEPTION
            'QA-02B.04 FAIL: Edicion pendiente';

    END IF;

    RAISE NOTICE
        'QA-02B.04 PASS: Edicion pendiente';

    -- =====================================
    -- QA-02B.05: RECHAZAR VERSION ANTIGUA
    -- =====================================

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.editar_solicitud_pendiente(

            v_editada.id,

            v_enviada.version,

            v_proyecto,

            'ida_vuelta',

            'QA - Edicion desactualizada',

            v_viajeros,

            v_servicios

        );

    EXCEPTION

        WHEN SQLSTATE '40001' THEN

            v_rechazado := TRUE;

    END;

    IF NOT v_rechazado THEN

        RAISE EXCEPTION
            'QA-02B.05 FAIL: Version antigua aceptada';

    END IF;

    RAISE NOTICE
        'QA-02B.05 PASS: Version antigua rechazada';

    -- =====================================
    -- QA-02B.06: DUPLICAR SOLICITUD
    -- =====================================

    v_duplicada := public.duplicar_solicitud(

        v_editada.id,

        gen_random_uuid()

    );

    IF v_duplicada.id IS NULL

       OR v_duplicada.id = v_editada.id

       OR v_duplicada.estado
          IS DISTINCT FROM 'borrador'

       OR v_duplicada.duplicada_de
          IS DISTINCT FROM v_editada.id

    THEN

        RAISE EXCEPTION
            'QA-02B.06 FAIL: Duplicacion incorrecta';

    END IF;

    RAISE NOTICE
        'QA-02B.06 PASS: Solicitud duplicada';

    -- Guardar referencias para comprobaciones
    -- internas posteriores.

    PERFORM set_config(
        'oval.qa.solicitud',
        v_editada.id::TEXT,
        TRUE
    );

    PERFORM set_config(
        'oval.qa.duplicada',
        v_duplicada.id::TEXT,
        TRUE
    );

    PERFORM set_config(
        'oval.qa.vuelo_ida',
        v_vuelo_ida::TEXT,
        TRUE
    );

    PERFORM set_config(
        'oval.qa.vuelo_regreso',
        v_vuelo_regreso::TEXT,
        TRUE
    );

    PERFORM set_config(
        'oval.qa.hotel',
        v_hotel::TEXT,
        TRUE
    );

END;
$$;

-- =========================================
-- 3. COMPROBAR INTEGRIDAD INTERNA
-- =========================================

RESET ROLE;

DO $$
DECLARE

    v_solicitud UUID :=
        current_setting('oval.qa.solicitud')::UUID;

    v_duplicada UUID :=
        current_setting('oval.qa.duplicada')::UUID;

    v_empleado UUID :=
        current_setting('oval.qa.empleado')::UUID;

BEGIN

    -- QA-02B.07: Cinco servicios.

    IF (

        SELECT count(*)

        FROM public.servicios

        WHERE solicitud_id = v_solicitud

        AND NOT cancelado

    ) <> 5 THEN

        RAISE EXCEPTION
            'QA-02B.07 FAIL: Cantidad de servicios';

    END IF;

    RAISE NOTICE
        'QA-02B.07 PASS: Cinco servicios activos';

    -- QA-02B.08: Distribucion de servicios.

    IF (

        SELECT count(*)

        FROM public.servicios

        WHERE solicitud_id = v_solicitud

        AND tipo = 'vuelo'

        AND NOT cancelado

    ) <> 2

    OR (

        SELECT count(*)

        FROM public.servicios

        WHERE solicitud_id = v_solicitud

        AND tipo = 'hotel'

        AND NOT cancelado

    ) <> 1

    OR (

        SELECT count(*)

        FROM public.servicios

        WHERE solicitud_id = v_solicitud

        AND tipo = 'traslado'

        AND NOT cancelado

    ) <> 2 THEN

        RAISE EXCEPTION
            'QA-02B.08 FAIL: Distribucion incorrecta';

    END IF;

    RAISE NOTICE
        'QA-02B.08 PASS: Tipos de servicio correctos';

    -- QA-02B.09: Asignaciones individuales.

    IF (

        SELECT count(DISTINCT sv.servicio_id)

        FROM public.servicio_viajeros sv

        JOIN public.solicitud_viajeros v

            ON v.id = sv.solicitud_viajero_id

        WHERE sv.solicitud_id = v_solicitud

        AND v.empleado_id = v_empleado

    ) <> 5 THEN

        RAISE EXCEPTION
            'QA-02B.09 FAIL: Asignaciones incorrectas';

    END IF;

    RAISE NOTICE
        'QA-02B.09 PASS: Cinco asignaciones';

    -- QA-02B.10: Equipaje personalizado.

    IF NOT EXISTS (

        SELECT 1

        FROM public.servicio_viajeros

        WHERE servicio_id =
            current_setting('oval.qa.vuelo_ida')::UUID

        AND equipaje_mochila

        AND NOT equipaje_10kg

        AND NOT equipaje_15kg

        AND equipaje_23kg

        AND preferencia_asiento = 'pasillo'

    ) THEN

        RAISE EXCEPTION
            'QA-02B.10 FAIL: Equipaje personalizado';

    END IF;

    RAISE NOTICE
        'QA-02B.10 PASS: Equipaje de 23 kg y asiento';

    -- QA-02B.11: Preferencias heredadas.

    IF NOT EXISTS (

        SELECT 1

        FROM public.servicio_viajeros sv

        JOIN public.solicitud_viajeros v

            ON v.id = sv.solicitud_viajero_id

        JOIN public.empleados e

            ON e.id = v.empleado_id

        WHERE sv.servicio_id =
            current_setting('oval.qa.vuelo_regreso')::UUID

        AND sv.equipaje_mochila
            IS NOT DISTINCT FROM e.equipaje_mochila

        AND sv.equipaje_10kg
            IS NOT DISTINCT FROM e.equipaje_10kg

        AND sv.equipaje_15kg
            IS NOT DISTINCT FROM e.equipaje_15kg

        AND sv.equipaje_23kg
            IS NOT DISTINCT FROM e.equipaje_23kg

        AND sv.preferencia_asiento
            IS NOT DISTINCT FROM e.preferencia_asiento

    ) THEN

        RAISE EXCEPTION
            'QA-02B.11 FAIL: Preferencias heredadas';

    END IF;

    RAISE NOTICE
        'QA-02B.11 PASS: Preferencias heredadas';

    -- QA-02B.12: Equipaje exclusivo de vuelos.

    IF EXISTS (

        SELECT 1

        FROM public.servicio_viajeros sv

        JOIN public.servicios s

            ON s.id = sv.servicio_id

        WHERE sv.solicitud_id = v_solicitud

        AND s.tipo <> 'vuelo'

        AND (

            sv.equipaje_mochila

            OR sv.equipaje_10kg

            OR sv.equipaje_15kg

            OR sv.equipaje_23kg

            OR sv.preferencia_asiento IS NOT NULL

        )

    ) THEN

        RAISE EXCEPTION
            'QA-02B.12 FAIL: Equipaje en servicio no aereo';

    END IF;

    RAISE NOTICE
        'QA-02B.12 PASS: Equipaje exclusivo de vuelos';

    -- QA-02B.13: Duracion del alojamiento.

    IF NOT EXISTS (

        SELECT 1

        FROM public.servicios

        WHERE id =
            current_setting('oval.qa.hotel')::UUID

        AND fecha_fin - fecha_inicio = 2

        AND cantidad_habitaciones = 1

    ) THEN

        RAISE EXCEPTION
            'QA-02B.13 FAIL: Alojamiento incorrecto';

    END IF;

    RAISE NOTICE
        'QA-02B.13 PASS: Dos noches de alojamiento';

    -- QA-02B.14: Duplicacion limpia.

    IF (

        SELECT count(*)

        FROM public.servicios

        WHERE solicitud_id = v_duplicada

    ) <> 5

    OR EXISTS (

        SELECT 1

        FROM public.servicios

        WHERE solicitud_id = v_duplicada

        AND (

            fecha_inicio IS NOT NULL

            OR fecha_fin IS NOT NULL

            OR hora_inicio IS NOT NULL

            OR hora_fin IS NOT NULL

        )

    )

    OR EXISTS (

        SELECT 1

        FROM public.reservas

        WHERE solicitud_id = v_duplicada

    ) THEN

        RAISE EXCEPTION
            'QA-02B.14 FAIL: Duplicacion no limpia';

    END IF;

    RAISE NOTICE
        'QA-02B.14 PASS: Duplicacion sin fechas ni reservas';

    -- QA-02B.15: Historial de envio y edicion.

    IF NOT EXISTS (

        SELECT 1

        FROM public.historial_solicitudes

        WHERE solicitud_id = v_solicitud

        AND evento = 'envio'

    )

    OR NOT EXISTS (

        SELECT 1

        FROM public.historial_solicitudes

        WHERE solicitud_id = v_solicitud

        AND evento = 'edicion'

    ) THEN

        RAISE EXCEPTION
            'QA-02B.15 FAIL: Historial incompleto';

    END IF;

    RAISE NOTICE
        'QA-02B.15 PASS: Trazabilidad de envio y edicion';

    -- QA-02B.16: Notificaciones a gestores.

    IF NOT EXISTS (

        SELECT 1

        FROM public.notificaciones n

        JOIN public.profiles p

            ON p.id = n.destinatario_id

        WHERE n.solicitud_id = v_solicitud

        AND n.tipo = 'nueva_solicitud'

        AND p.rol = 'gestor'

    )

    OR NOT EXISTS (

        SELECT 1

        FROM public.notificaciones n

        JOIN public.profiles p

            ON p.id = n.destinatario_id

        WHERE n.solicitud_id = v_solicitud

        AND n.tipo = 'solicitud_modificada'

        AND p.rol = 'gestor'

    ) THEN

        RAISE EXCEPTION
            'QA-02B.16 FAIL: Notificaciones incompletas';

    END IF;

    RAISE NOTICE
        'QA-02B.16 PASS: Notificaciones generadas';

END;
$$;

-- =========================================
-- 4. RESULTADO FINAL
-- =========================================

SELECT

    'QA-02B' AS bloque,

    'PASS' AS resultado,

    16 AS pruebas_superadas,

    'Itinerarios, equipaje, envio, edicion y duplicacion'
        AS descripcion;

ROLLBACK;