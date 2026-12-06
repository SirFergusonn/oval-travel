BEGIN;

-- OVAL TRAVEL
-- 08_motor_itinerarios.sql
-- Motor de itinerarios grupales

-- =========================================
-- 1. VALIDACION DE VIAJEROS ELEGIBLES
-- =========================================

CREATE OR REPLACE FUNCTION
private.empleado_elegible(
    p_empleado_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.empleados e
        JOIN public.profiles p
          ON p.empleado_id = e.id
        JOIN auth.users u
          ON u.id = p.id
        WHERE e.id = p_empleado_id
          AND e.activo = TRUE
          AND p.activo = TRUE
          AND u.email_confirmed_at IS NOT NULL
          AND lower(trim(u.email)) = e.correo
    );
$$;

-- =========================================
-- 2. PREFERENCIAS PARA EL ITINERARIO
-- =========================================

CREATE OR REPLACE FUNCTION
public.preferencias_viajeros(
    p_solicitud_id UUID,
    p_empleados UUID[]
)
RETURNS TABLE (
    empleado_id UUID,
    nombre TEXT,
    preferencia_asiento TEXT,
    aerolinea_preferida TEXT,
    hotel_preferido TEXT,
    equipaje_mochila BOOLEAN,
    equipaje_10kg BOOLEAN,
    equipaje_15kg BOOLEAN,
    equipaje_23kg BOOLEAN
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_usuario_activo();

    IF NOT EXISTS (
        SELECT 1
        FROM public.solicitudes s
        WHERE s.id = p_solicitud_id
          AND s.solicitante_id = auth.uid()
          AND s.estado IN (
              'borrador',
              'pendiente'
          )
    ) THEN
        RAISE EXCEPTION
            'Solicitud no disponible'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        e.id,
        e.nombre,
        e.preferencia_asiento,
        e.aerolinea_preferida,
        e.hotel_preferido,
        e.equipaje_mochila,
        e.equipaje_10kg,
        e.equipaje_15kg,
        e.equipaje_23kg
    FROM public.empleados e
    WHERE e.id = ANY(p_empleados)
      AND private.empleado_elegible(e.id)
      AND EXISTS (
          SELECT 1
          FROM public.solicitud_viajeros sv
          WHERE sv.solicitud_id = p_solicitud_id
            AND sv.empleado_id = e.id
      )
    ORDER BY e.nombre;

END;
$$;

-- =========================================
-- 3. GUARDADO TRANSACCIONAL
-- =========================================

CREATE OR REPLACE FUNCTION
public.guardar_itinerario(
    p_solicitud_id UUID,
    p_version BIGINT,
    p_viajeros JSONB,
    p_servicios JSONB
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_viajero JSONB;
    v_servicio JSONB;
    v_asignacion JSONB;

    v_empleado_id UUID;
    v_servicio_id UUID;
    v_viajero_id UUID;

    v_tipo public.tipo_servicio;

    v_empleado public.empleados%ROWTYPE;

    v_empleados UUID[] := ARRAY[]::UUID[];
    v_servicios UUID[] := ARRAY[]::UUID[];

    v_orden INTEGER := 0;

BEGIN

    -- Validacion de identidad, propiedad,
    -- estado y version de la solicitud.

    v_solicitud :=
        private.exigir_solicitud_editable(
            p_solicitud_id,
            p_version
        );

    -- En esta etapa solo guardamos borradores.
    -- La edicion pendiente tendra validacion
    -- integral antes de confirmar cambios.

    IF v_solicitud.estado <> 'borrador' THEN
        RAISE EXCEPTION
            'Esta operacion requiere un borrador';
    END IF;

    IF jsonb_typeof(p_viajeros)
        IS DISTINCT FROM 'array'
    THEN
        RAISE EXCEPTION
            'Formato de viajeros invalido';
    END IF;

    IF jsonb_typeof(p_servicios)
        IS DISTINCT FROM 'array'
    THEN
        RAISE EXCEPTION
            'Formato de servicios invalido';
    END IF;

    -- Un borrador nunca debe tener reservas.

    IF EXISTS (
        SELECT 1
        FROM public.reservas
        WHERE solicitud_id = p_solicitud_id
    ) THEN
        RAISE EXCEPTION
            'El itinerario contiene reservas registradas';
    END IF;

    -- =====================================
    -- 4. VALIDACION DE VIAJEROS
    -- =====================================

    FOR v_viajero IN
        SELECT value
        FROM jsonb_array_elements(p_viajeros)
    LOOP

        IF jsonb_typeof(v_viajero)
            IS DISTINCT FROM 'object'
        THEN
            RAISE EXCEPTION
                'Formato de viajero invalido';
        END IF;

        v_empleado_id :=
            (v_viajero->>'empleado_id')::UUID;

        IF v_empleado_id IS NULL
           OR NOT private.empleado_elegible(
               v_empleado_id
           )
        THEN
            RAISE EXCEPTION
                'Uno de los viajeros no tiene una cuenta activa';
        END IF;

        IF v_empleado_id = ANY(v_empleados)
        THEN
            RAISE EXCEPTION
                'Hay viajeros duplicados';
        END IF;

        v_empleados :=
            array_append(
                v_empleados,
                v_empleado_id
            );

    END LOOP;

    -- =====================================
    -- 5. LIMPIEZA DE ASIGNACIONES PREVIAS
    -- =====================================

    DELETE FROM public.servicio_viajeros
    WHERE solicitud_id = p_solicitud_id;

    -- =====================================
    -- 6. ACTUALIZACION DE VIAJEROS
    -- =====================================

    FOR v_viajero IN
        SELECT value
        FROM jsonb_array_elements(p_viajeros)
    LOOP

        INSERT INTO public.solicitud_viajeros (
            solicitud_id,
            empleado_id,
            observaciones
        )
        VALUES (
            p_solicitud_id,
            (v_viajero->>'empleado_id')::UUID,
            NULLIF(
                trim(v_viajero->>'observaciones'),
                ''
            )
        )
        ON CONFLICT (
            solicitud_id,
            empleado_id
        )
        DO UPDATE SET
            observaciones =
                EXCLUDED.observaciones;

    END LOOP;

    DELETE FROM public.solicitud_viajeros
    WHERE solicitud_id = p_solicitud_id
      AND NOT (
          empleado_id = ANY(v_empleados)
      );

    -- =====================================
    -- 7. ACTUALIZACION DE SERVICIOS
    -- =====================================

    FOR v_servicio IN
        SELECT value
        FROM jsonb_array_elements(p_servicios)
    LOOP

        IF jsonb_typeof(v_servicio)
            IS DISTINCT FROM 'object'
        THEN
            RAISE EXCEPTION
                'Formato de servicio invalido';
        END IF;

        v_servicio_id :=
            COALESCE(
                (v_servicio->>'id')::UUID,
                gen_random_uuid()
            );

        IF v_servicio_id = ANY(v_servicios)
        THEN
            RAISE EXCEPTION
                'Hay servicios duplicados';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM public.servicios se
            WHERE se.id = v_servicio_id
              AND se.solicitud_id
                  <> p_solicitud_id
        ) THEN
            RAISE EXCEPTION
                'Identificador de servicio invalido';
        END IF;

        v_tipo :=
            (v_servicio->>'tipo')
            ::public.tipo_servicio;

        IF v_tipo IS NULL THEN
            RAISE EXCEPTION
                'El servicio requiere un tipo';
        END IF;

        v_orden := v_orden + 1;

        v_servicios :=
            array_append(
                v_servicios,
                v_servicio_id
            );

        INSERT INTO public.servicios (
            id,
            solicitud_id,
            tipo,
            orden,
            ciudad_origen,
            ciudad_destino,
            pais_origen,
            pais_destino,
            aeropuerto_origen,
            aeropuerto_destino,
            fecha_inicio,
            fecha_fin,
            hora_inicio,
            hora_fin,
            zona_horaria_inicio,
            zona_horaria_fin,
            franja_horaria_preferida,
            aerolinea,
            numero_vuelo,
            nombre_hotel,
            direccion_hotel,
            tipo_habitacion,
            cantidad_habitaciones,
            servicios_hotel,
            preferencia_hotel,
            sentido_traslado,
            direccion_recogida,
            direccion_destino,
            tipo_transporte,
            observaciones
        )
        VALUES (
            v_servicio_id,
            p_solicitud_id,
            v_tipo,
            v_orden,
            NULLIF(trim(v_servicio->>'ciudad_origen'), ''),
            NULLIF(trim(v_servicio->>'ciudad_destino'), ''),
            NULLIF(trim(v_servicio->>'pais_origen'), ''),
            NULLIF(trim(v_servicio->>'pais_destino'), ''),
            upper(NULLIF(trim(v_servicio->>'aeropuerto_origen'), '')),
            upper(NULLIF(trim(v_servicio->>'aeropuerto_destino'), '')),
            NULLIF(v_servicio->>'fecha_inicio', '')::DATE,
            NULLIF(v_servicio->>'fecha_fin', '')::DATE,
            NULLIF(v_servicio->>'hora_inicio', '')::TIME,
            NULLIF(v_servicio->>'hora_fin', '')::TIME,
            NULLIF(trim(v_servicio->>'zona_horaria_inicio'), ''),
            NULLIF(trim(v_servicio->>'zona_horaria_fin'), ''),
            NULLIF(trim(v_servicio->>'franja_horaria_preferida'), ''),
            NULLIF(trim(v_servicio->>'aerolinea'), ''),
            NULLIF(trim(v_servicio->>'numero_vuelo'), ''),
            NULLIF(trim(v_servicio->>'nombre_hotel'), ''),
            NULLIF(trim(v_servicio->>'direccion_hotel'), ''),
            NULLIF(trim(v_servicio->>'tipo_habitacion'), ''),
            NULLIF(v_servicio->>'cantidad_habitaciones', '')::INTEGER,
            NULLIF(trim(v_servicio->>'servicios_hotel'), ''),
            NULLIF(trim(v_servicio->>'preferencia_hotel'), ''),
            NULLIF(trim(v_servicio->>'sentido_traslado'), ''),
            NULLIF(trim(v_servicio->>'direccion_recogida'), ''),
            NULLIF(trim(v_servicio->>'direccion_destino'), ''),
            NULLIF(trim(v_servicio->>'tipo_transporte'), ''),
            NULLIF(trim(v_servicio->>'observaciones'), '')
        )
        ON CONFLICT (id)
        DO UPDATE SET
            tipo = EXCLUDED.tipo,
            orden = EXCLUDED.orden,
            ciudad_origen = EXCLUDED.ciudad_origen,
            ciudad_destino = EXCLUDED.ciudad_destino,
            pais_origen = EXCLUDED.pais_origen,
            pais_destino = EXCLUDED.pais_destino,
            aeropuerto_origen = EXCLUDED.aeropuerto_origen,
            aeropuerto_destino = EXCLUDED.aeropuerto_destino,
            fecha_inicio = EXCLUDED.fecha_inicio,
            fecha_fin = EXCLUDED.fecha_fin,
            hora_inicio = EXCLUDED.hora_inicio,
            hora_fin = EXCLUDED.hora_fin,
            zona_horaria_inicio = EXCLUDED.zona_horaria_inicio,
            zona_horaria_fin = EXCLUDED.zona_horaria_fin,
            franja_horaria_preferida = EXCLUDED.franja_horaria_preferida,
            aerolinea = EXCLUDED.aerolinea,
            numero_vuelo = EXCLUDED.numero_vuelo,
            nombre_hotel = EXCLUDED.nombre_hotel,
            direccion_hotel = EXCLUDED.direccion_hotel,
            tipo_habitacion = EXCLUDED.tipo_habitacion,
            cantidad_habitaciones = EXCLUDED.cantidad_habitaciones,
            servicios_hotel = EXCLUDED.servicios_hotel,
            preferencia_hotel = EXCLUDED.preferencia_hotel,
            sentido_traslado = EXCLUDED.sentido_traslado,
            direccion_recogida = EXCLUDED.direccion_recogida,
            direccion_destino = EXCLUDED.direccion_destino,
            tipo_transporte = EXCLUDED.tipo_transporte,
            observaciones = EXCLUDED.observaciones
        WHERE public.servicios.solicitud_id =
              p_solicitud_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Identificador de servicio invalido';
        END IF;

        -- =================================
        -- 8. ASIGNACIONES INDIVIDUALES
        -- =================================

        IF jsonb_typeof(
            v_servicio->'viajeros'
        ) IS DISTINCT FROM 'array'
        THEN
            RAISE EXCEPTION
                'Formato de asignaciones invalido';
        END IF;

        FOR v_asignacion IN
            SELECT value
            FROM jsonb_array_elements(
                v_servicio->'viajeros'
            )
        LOOP

            v_empleado_id :=
                (v_asignacion->>'empleado_id')
                ::UUID;

            SELECT sv.id
            INTO v_viajero_id
            FROM public.solicitud_viajeros sv
            WHERE sv.solicitud_id =
                  p_solicitud_id
              AND sv.empleado_id =
                  v_empleado_id;

            IF NOT FOUND THEN
                RAISE EXCEPTION
                    'El viajero no pertenece a la solicitud';
            END IF;

            SELECT *
            INTO v_empleado
            FROM public.empleados
            WHERE id = v_empleado_id;

            INSERT INTO public.servicio_viajeros (
                solicitud_id,
                servicio_id,
                solicitud_viajero_id,
                equipaje_mochila,
                equipaje_10kg,
                equipaje_15kg,
                equipaje_23kg,
                preferencia_asiento,
                observaciones
            )
            VALUES (
                p_solicitud_id,
                v_servicio_id,
                v_viajero_id,

                CASE WHEN v_tipo = 'vuelo'
                THEN COALESCE(
                    (v_asignacion->>'equipaje_mochila')::BOOLEAN,
                    v_empleado.equipaje_mochila
                )
                ELSE FALSE END,

                CASE WHEN v_tipo = 'vuelo'
                THEN COALESCE(
                    (v_asignacion->>'equipaje_10kg')::BOOLEAN,
                    v_empleado.equipaje_10kg
                )
                ELSE FALSE END,

                CASE WHEN v_tipo = 'vuelo'
                THEN COALESCE(
                    (v_asignacion->>'equipaje_15kg')::BOOLEAN,
                    v_empleado.equipaje_15kg
                )
                ELSE FALSE END,

                CASE WHEN v_tipo = 'vuelo'
                THEN COALESCE(
                    v_asignacion->>'preferencia_asiento',
                    v_empleado.preferencia_asiento
                )
                ELSE NULL END,

                NULLIF(
                    trim(v_asignacion->>'observaciones'),
                    ''
                )
            );

        END LOOP;

    END LOOP;

    -- =====================================
    -- 9. RETIRAR SERVICIOS DEL BORRADOR
    -- =====================================

    DELETE FROM public.servicios
    WHERE solicitud_id = p_solicitud_id
      AND NOT (
          id = ANY(v_servicios)
      );

    -- =====================================
    -- 10. ACTUALIZAR VERSION
    -- =====================================

    UPDATE public.solicitudes
    SET updated_at = now()
    WHERE id = p_solicitud_id
    RETURNING * INTO v_solicitud;

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 11. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION
    private.empleado_elegible(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    public.preferencias_viajeros(UUID, UUID[]),
    public.guardar_itinerario(
        UUID,
        BIGINT,
        JSONB,
        JSONB
    )
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.preferencias_viajeros(UUID, UUID[]),
    public.guardar_itinerario(
        UUID,
        BIGINT,
        JSONB,
        JSONB
    )
TO authenticated;

COMMIT;