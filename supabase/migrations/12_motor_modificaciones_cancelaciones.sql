BEGIN;

-- OVAL TRAVEL
-- 12_motor_modificaciones_cancelaciones.sql

-- =========================================
-- 1. VALIDACION DE MOTIVOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.validar_motivo(p_motivo TEXT)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
BEGIN

    IF NULLIF(trim(p_motivo), '') IS NULL
       OR length(p_motivo) > 2000
    THEN
        RAISE EXCEPTION
            'Indica un motivo valido';
    END IF;

    RETURN trim(p_motivo);

END;
$$;

-- =========================================
-- 2. RECALCULAR ESTADO DE LA SOLICITUD
-- =========================================

CREATE OR REPLACE FUNCTION
private.recalcular_estado_solicitud(
    p_solicitud_id UUID
)
RETURNS public.estado_solicitud
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_completa BOOLEAN;

BEGIN

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solicitud no disponible';
    END IF;

    IF v_solicitud.estado NOT IN (
        'en_gestion',
        'confirmada'
    ) THEN
        RETURN v_solicitud.estado;
    END IF;

    SELECT

        EXISTS (
            SELECT 1
            FROM public.solicitud_viajeros sv
            WHERE sv.solicitud_id =
                  p_solicitud_id
        )

        AND EXISTS (
            SELECT 1
            FROM public.servicios se
            WHERE se.solicitud_id =
                  p_solicitud_id
              AND se.tipo = 'vuelo'
              AND NOT se.cancelado
        )

        AND NOT EXISTS (

            SELECT 1
            FROM public.servicios se
            WHERE se.solicitud_id =
                  p_solicitud_id
              AND NOT se.cancelado
              AND NOT private.servicio_cubierto(
                  se.id
              )

        )

        AND NOT EXISTS (

            SELECT 1
            FROM public.solicitud_viajeros sv

            WHERE sv.solicitud_id =
                  p_solicitud_id

              AND NOT EXISTS (

                  SELECT 1

                  FROM public.servicio_viajeros sev

                  JOIN public.servicios se
                    ON se.id = sev.servicio_id

                  WHERE sev.solicitud_viajero_id =
                        sv.id
                    AND se.tipo = 'vuelo'
                    AND NOT se.cancelado

              )

        )

    INTO v_completa;

    -- Si pierde cobertura, regresar a gestion.

    IF v_solicitud.estado = 'confirmada'
       AND NOT v_completa
    THEN

        UPDATE public.solicitudes
        SET
            estado = 'en_gestion',
            confirmada_at = NULL
        WHERE id = p_solicitud_id
        RETURNING * INTO v_solicitud;

        PERFORM private.registrar_evento(
            p_solicitud_id,
            'edicion',
            'Solicitud reabierta por cambios en sus reservas',
            'confirmada',
            'en_gestion',
            FALSE
        );

        PERFORM private.notificar(
            v_solicitud.solicitante_id,
            p_solicitud_id,
            'solicitud_modificada',
            'Tu viaje presenta cambios',
            'El equipo administrativo esta actualizando las reservas.',
            'reapertura:' ||
                p_solicitud_id::TEXT ||
                ':' ||
                v_solicitud.version::TEXT
        );

    ELSIF v_solicitud.estado = 'en_gestion'
          AND v_completa
    THEN

        PERFORM private.evaluar_confirmacion(
            p_solicitud_id
        );

    END IF;

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id;

    RETURN v_solicitud.estado;

END;
$$;

-- =========================================
-- 3. ACTUALIZAR DATOS DEFINITIVOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.actualizar_servicio_definitivo(
    p_solicitud_id UUID,
    p_servicio_id UUID,
    p_version BIGINT,
    p_datos JSONB,
    p_motivo TEXT
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_anterior public.servicios%ROWTYPE;

    v_nuevo public.servicios%ROWTYPE;

    v_motivo TEXT;

    v_campos TEXT[];

BEGIN

    v_solicitud :=
        private.exigir_solicitud_gestionable(
            p_solicitud_id,
            p_version
        );

    IF v_solicitud.estado NOT IN (
        'en_gestion',
        'confirmada'
    ) THEN
        RAISE EXCEPTION
            'Inicia la gestion de la solicitud';
    END IF;

    v_motivo :=
        private.validar_motivo(p_motivo);

    IF jsonb_typeof(p_datos)
        IS DISTINCT FROM 'object'
    THEN
        RAISE EXCEPTION
            'Formato de datos invalido';
    END IF;

    IF pg_column_size(p_datos) > 65536 THEN
        RAISE EXCEPTION
            'Los datos superan el limite permitido';
    END IF;

    SELECT *
    INTO v_anterior
    FROM public.servicios
    WHERE id = p_servicio_id
      AND solicitud_id = p_solicitud_id
      AND NOT cancelado
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Servicio no disponible';
    END IF;

    -- No modificar un servicio con reservas
    -- activas. Primero debe gestionarse
    -- la reserva existente.

    IF EXISTS (

        SELECT 1
        FROM public.reserva_servicios rs

        JOIN public.reservas r
          ON r.id = rs.reserva_id

        WHERE rs.servicio_id = p_servicio_id
          AND NOT r.cancelada

    ) THEN

        RAISE EXCEPTION
            'El servicio tiene reservas activas';

    END IF;

    -- Campos autorizados por tipo de servicio.

    v_campos := CASE v_anterior.tipo

        WHEN 'vuelo' THEN ARRAY[
            'ciudad_origen',
            'ciudad_destino',
            'pais_origen',
            'pais_destino',
            'aeropuerto_origen',
            'aeropuerto_destino',
            'fecha_inicio',
            'fecha_fin',
            'hora_inicio',
            'hora_fin',
            'zona_horaria_inicio',
            'zona_horaria_fin',
            'aerolinea',
            'numero_vuelo',
            'observaciones'
        ]

        WHEN 'hotel' THEN ARRAY[
            'ciudad_destino',
            'pais_destino',
            'nombre_hotel',
            'direccion_hotel',
            'fecha_inicio',
            'fecha_fin',
            'tipo_habitacion',
            'cantidad_habitaciones',
            'servicios_hotel',
            'observaciones'
        ]

        WHEN 'traslado' THEN ARRAY[
            'ciudad_origen',
            'ciudad_destino',
            'fecha_inicio',
            'hora_inicio',
            'zona_horaria_inicio',
            'sentido_traslado',
            'direccion_recogida',
            'direccion_destino',
            'tipo_transporte',
            'observaciones'
        ]

    END;

    IF EXISTS (

        SELECT 1
        FROM jsonb_object_keys(p_datos) k(campo)
        WHERE NOT (k.campo = ANY(v_campos))

    ) THEN

        RAISE EXCEPTION
            'Se enviaron campos no autorizados';

    END IF;

    -- Mantener campos que no fueron modificados.

    SELECT *
    INTO v_nuevo
    FROM jsonb_populate_record(
        v_anterior,
        p_datos
    );

    -- Validar zonas horarias.

    IF v_nuevo.zona_horaria_inicio IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM pg_catalog.pg_timezone_names
           WHERE name =
                 v_nuevo.zona_horaria_inicio
       )
    THEN
        RAISE EXCEPTION
            'Zona horaria de salida invalida';
    END IF;

    IF v_nuevo.zona_horaria_fin IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM pg_catalog.pg_timezone_names
           WHERE name =
                 v_nuevo.zona_horaria_fin
       )
    THEN
        RAISE EXCEPTION
            'Zona horaria de llegada invalida';
    END IF;

    -- Validar cronologia cuando se conocen
    -- las fechas, horas y zonas horarias.

    IF v_nuevo.tipo = 'vuelo'
       AND v_nuevo.fecha_inicio IS NOT NULL
       AND v_nuevo.fecha_fin IS NOT NULL
       AND v_nuevo.hora_inicio IS NOT NULL
       AND v_nuevo.hora_fin IS NOT NULL
       AND v_nuevo.zona_horaria_inicio IS NOT NULL
       AND v_nuevo.zona_horaria_fin IS NOT NULL
    THEN

        IF (
            (v_nuevo.fecha_fin +
             v_nuevo.hora_fin)
            AT TIME ZONE
                v_nuevo.zona_horaria_fin
        ) <= (
            (v_nuevo.fecha_inicio +
             v_nuevo.hora_inicio)
            AT TIME ZONE
                v_nuevo.zona_horaria_inicio
        )
        THEN
            RAISE EXCEPTION
                'La llegada debe ser posterior a la salida';
        END IF;

    END IF;

    IF v_nuevo.tipo = 'vuelo'
       AND v_nuevo.aeropuerto_origen IS NOT NULL
       AND v_nuevo.aeropuerto_destino IS NOT NULL
       AND upper(trim(v_nuevo.aeropuerto_origen)) =
           upper(trim(v_nuevo.aeropuerto_destino))
    THEN
        RAISE EXCEPTION
            'El origen y destino deben ser diferentes';
    END IF;

    UPDATE public.servicios
    SET

        ciudad_origen =
            v_nuevo.ciudad_origen,

        ciudad_destino =
            v_nuevo.ciudad_destino,

        pais_origen =
            v_nuevo.pais_origen,

        pais_destino =
            v_nuevo.pais_destino,

        aeropuerto_origen =
            upper(trim(v_nuevo.aeropuerto_origen)),

        aeropuerto_destino =
            upper(trim(v_nuevo.aeropuerto_destino)),

        fecha_inicio =
            v_nuevo.fecha_inicio,

        fecha_fin =
            v_nuevo.fecha_fin,

        hora_inicio =
            v_nuevo.hora_inicio,

        hora_fin =
            v_nuevo.hora_fin,

        zona_horaria_inicio =
            v_nuevo.zona_horaria_inicio,

        zona_horaria_fin =
            v_nuevo.zona_horaria_fin,

        aerolinea =
            v_nuevo.aerolinea,

        numero_vuelo =
            v_nuevo.numero_vuelo,

        nombre_hotel =
            v_nuevo.nombre_hotel,

        direccion_hotel =
            v_nuevo.direccion_hotel,

        tipo_habitacion =
            v_nuevo.tipo_habitacion,

        cantidad_habitaciones =
            v_nuevo.cantidad_habitaciones,

        servicios_hotel =
            v_nuevo.servicios_hotel,

        sentido_traslado =
            v_nuevo.sentido_traslado,

        direccion_recogida =
            v_nuevo.direccion_recogida,

        direccion_destino =
            v_nuevo.direccion_destino,

        tipo_transporte =
            v_nuevo.tipo_transporte,

        observaciones =
            v_nuevo.observaciones

    WHERE id = p_servicio_id

    RETURNING * INTO v_nuevo;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'edicion',
        'Datos definitivos actualizados: ' ||
            v_motivo,
        NULL,
        NULL,
        TRUE,
        to_jsonb(v_anterior),
        to_jsonb(v_nuevo)
    );

    UPDATE public.solicitudes
    SET updated_at = now()
    WHERE id = p_solicitud_id;

    PERFORM private.recalcular_estado_solicitud(
        p_solicitud_id
    );

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id;

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 4. CANCELAR RESERVA INDIVIDUAL
-- =========================================

CREATE OR REPLACE FUNCTION
public.cancelar_reserva(
    p_solicitud_id UUID,
    p_reserva_id UUID,
    p_version BIGINT,
    p_motivo TEXT
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_reserva public.reservas%ROWTYPE;

    v_motivo TEXT;

BEGIN

    v_solicitud :=
        private.exigir_solicitud_gestionable(
            p_solicitud_id,
            p_version
        );

    v_motivo :=
        private.validar_motivo(p_motivo);

    SELECT *
    INTO v_reserva
    FROM public.reservas
    WHERE id = p_reserva_id
      AND solicitud_id = p_solicitud_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Reserva no disponible';
    END IF;

    IF v_reserva.cancelada THEN
        RETURN v_solicitud;
    END IF;

    UPDATE public.reservas
    SET
        cancelada = TRUE,
        cancelada_at = now(),
        motivo_cancelacion = v_motivo
    WHERE id = p_reserva_id;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'reserva_cancelada',
        'Reserva cancelada: ' || v_motivo,
        NULL,
        NULL,
        TRUE,
        to_jsonb(v_reserva),
        jsonb_build_object(
            'reserva_id', p_reserva_id,
            'cancelada', TRUE
        )
    );

    UPDATE public.solicitudes
    SET updated_at = now()
    WHERE id = p_solicitud_id;

    PERFORM private.recalcular_estado_solicitud(
        p_solicitud_id
    );

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id;

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 5. CANCELAR UN SERVICIO
-- =========================================

CREATE OR REPLACE FUNCTION
public.cancelar_servicio(
    p_solicitud_id UUID,
    p_servicio_id UUID,
    p_version BIGINT,
    p_motivo TEXT
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_servicio public.servicios%ROWTYPE;

    v_motivo TEXT;

BEGIN

    v_solicitud :=
        private.exigir_solicitud_gestionable(
            p_solicitud_id,
            p_version
        );

    v_motivo :=
        private.validar_motivo(p_motivo);

    SELECT *
    INTO v_servicio
    FROM public.servicios
    WHERE id = p_servicio_id
      AND solicitud_id = p_solicitud_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Servicio no disponible';
    END IF;

    IF v_servicio.cancelado THEN
        RETURN v_solicitud;
    END IF;

    -- Evitar cancelar indirectamente reservas
    -- compartidas con otros servicios.

    IF EXISTS (

        SELECT 1
        FROM public.reserva_servicios rs

        JOIN public.reservas r
          ON r.id = rs.reserva_id

        WHERE rs.servicio_id = p_servicio_id
          AND NOT r.cancelada

    ) THEN

        RAISE EXCEPTION
            'Gestiona primero las reservas activas del servicio';

    END IF;

    UPDATE public.servicios
    SET
        cancelado = TRUE,
        cancelado_at = now(),
        motivo_cancelacion = v_motivo
    WHERE id = p_servicio_id;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'servicio_cancelado',
        'Servicio cancelado: ' || v_motivo,
        NULL,
        NULL,
        TRUE,
        to_jsonb(v_servicio),
        jsonb_build_object(
            'servicio_id', p_servicio_id,
            'cancelado', TRUE
        )
    );

    UPDATE public.solicitudes
    SET updated_at = now()
    WHERE id = p_solicitud_id;

    PERFORM private.recalcular_estado_solicitud(
        p_solicitud_id
    );

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id;

    PERFORM private.notificar(
        v_solicitud.solicitante_id,
        p_solicitud_id,
        'solicitud_modificada',
        'Tu itinerario fue actualizado',
        'El equipo administrativo cancelo uno de los servicios.',
        'servicio_cancelado:' ||
            p_servicio_id::TEXT
    );

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 6. CANCELACION ADMINISTRATIVA TOTAL
-- =========================================

CREATE OR REPLACE FUNCTION
public.cancelar_solicitud_administrativa(
    p_solicitud_id UUID,
    p_version BIGINT,
    p_motivo TEXT
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_estado_anterior public.estado_solicitud;

    v_motivo TEXT;

    v_reserva public.reservas%ROWTYPE;

    v_servicio public.servicios%ROWTYPE;

BEGIN

    v_solicitud :=
        private.exigir_solicitud_gestionable(
            p_solicitud_id,
            p_version
        );

    v_motivo :=
        private.validar_motivo(p_motivo);

    v_estado_anterior :=
        v_solicitud.estado;

    -- Cancelar reservas conservando historial.

    FOR v_reserva IN

        SELECT *
        FROM public.reservas
        WHERE solicitud_id = p_solicitud_id
          AND NOT cancelada
        FOR UPDATE

    LOOP

        UPDATE public.reservas
        SET
            cancelada = TRUE,
            cancelada_at = now(),
            motivo_cancelacion = v_motivo
        WHERE id = v_reserva.id;

        PERFORM private.registrar_evento(
            p_solicitud_id,
            'reserva_cancelada',
            'Reserva cancelada por cancelacion total',
            NULL,
            NULL,
            TRUE,
            to_jsonb(v_reserva),
            jsonb_build_object(
                'reserva_id', v_reserva.id,
                'cancelada', TRUE
            )
        );

    END LOOP;

    -- Cancelar servicios.

    FOR v_servicio IN

        SELECT *
        FROM public.servicios
        WHERE solicitud_id = p_solicitud_id
          AND NOT cancelado
        FOR UPDATE

    LOOP

        UPDATE public.servicios
        SET
            cancelado = TRUE,
            cancelado_at = now(),
            motivo_cancelacion = v_motivo
        WHERE id = v_servicio.id;

        PERFORM private.registrar_evento(
            p_solicitud_id,
            'servicio_cancelado',
            'Servicio cancelado por cancelacion total',
            NULL,
            NULL,
            TRUE,
            to_jsonb(v_servicio),
            jsonb_build_object(
                'servicio_id', v_servicio.id,
                'cancelado', TRUE
            )
        );

    END LOOP;

    -- Cancelar solicitud.

    UPDATE public.solicitudes
    SET
        estado = 'cancelada',
        cancelada_at = now(),
        motivo_cancelacion = v_motivo
    WHERE id = p_solicitud_id
    RETURNING * INTO v_solicitud;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'cancelacion',
        'Solicitud cancelada por administracion: ' ||
            v_motivo,
        v_estado_anterior,
        'cancelada',
        TRUE
    );

    PERFORM private.notificar(
        v_solicitud.solicitante_id,
        p_solicitud_id,
        'solicitud_cancelada',
        'Tu viaje fue cancelado',
        'Consulta el estado de tu solicitud en Oval Travel.',
        'cancelacion_administrativa:' ||
            p_solicitud_id::TEXT
    );

    -- No eliminar ni modificar movimientos
    -- financieros existentes.

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 7. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION
    private.validar_motivo(TEXT),
    private.recalcular_estado_solicitud(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    public.actualizar_servicio_definitivo(
        UUID, UUID, BIGINT, JSONB, TEXT
    ),
    public.cancelar_reserva(
        UUID, UUID, BIGINT, TEXT
    ),
    public.cancelar_servicio(
        UUID, UUID, BIGINT, TEXT
    ),
    public.cancelar_solicitud_administrativa(
        UUID, BIGINT, TEXT
    )
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.actualizar_servicio_definitivo(
        UUID, UUID, BIGINT, JSONB, TEXT
    ),
    public.cancelar_reserva(
        UUID, UUID, BIGINT, TEXT
    ),
    public.cancelar_servicio(
        UUID, UUID, BIGINT, TEXT
    ),
    public.cancelar_solicitud_administrativa(
        UUID, BIGINT, TEXT
    )
TO authenticated;

COMMIT;