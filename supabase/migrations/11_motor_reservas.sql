BEGIN;

-- OVAL TRAVEL
-- 11_motor_reservas.sql

-- =========================================
-- 1. RELACIONES COMPLEMENTARIAS
-- =========================================

ALTER TABLE public.reserva_servicios
ADD CONSTRAINT reserva_servicios_relacion_unique
UNIQUE (
    solicitud_id,
    reserva_id,
    servicio_id
);

ALTER TABLE public.servicio_viajeros
ADD CONSTRAINT servicio_viajeros_relacion_unique
UNIQUE (
    solicitud_id,
    servicio_id,
    solicitud_viajero_id
);

CREATE TABLE public.reserva_servicio_viajeros (

    id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    solicitud_id UUID NOT NULL,

    reserva_id UUID NOT NULL,

    servicio_id UUID NOT NULL,

    solicitud_viajero_id UUID NOT NULL,

    asiento_asignado TEXT,

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT now(),

    UNIQUE (
        reserva_id,
        servicio_id,
        solicitud_viajero_id
    ),

    FOREIGN KEY (
        solicitud_id,
        reserva_id,
        servicio_id
    )
    REFERENCES public.reserva_servicios (
        solicitud_id,
        reserva_id,
        servicio_id
    ),

    FOREIGN KEY (
        solicitud_id,
        servicio_id,
        solicitud_viajero_id
    )
    REFERENCES public.servicio_viajeros (
        solicitud_id,
        servicio_id,
        solicitud_viajero_id
    )

);

CREATE INDEX reserva_viajeros_cobertura_idx
ON public.reserva_servicio_viajeros (
    servicio_id,
    solicitud_viajero_id
);

ALTER TABLE public.reserva_servicio_viajeros
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
public.reserva_servicio_viajeros
FROM PUBLIC, anon, authenticated;

CREATE POLICY reserva_viajeros_lectura_gestor
ON public.reserva_servicio_viajeros
FOR SELECT
TO authenticated
USING (
    private.es_gestor()
    AND private.puede_ver_solicitud(
        solicitud_id
    )
);

GRANT SELECT ON
public.reserva_servicio_viajeros
TO authenticated;

-- =========================================
-- 2. IDEMPOTENCIA Y COSTOS
-- =========================================

ALTER TABLE public.reservas
ADD COLUMN clave_registro UUID;

CREATE UNIQUE INDEX reservas_registro_unico
ON public.reservas (
    solicitud_id,
    clave_registro
)
WHERE clave_registro IS NOT NULL;

CREATE UNIQUE INDEX movimientos_compra_unica
ON public.movimientos_costos (
    reserva_id
)
WHERE tipo_movimiento = 'compra';

ALTER TABLE public.movimientos_costos
ADD CONSTRAINT movimientos_valor_finito
CHECK (
    valor_cop <> 'NaN'::NUMERIC
    AND valor_cop <> 'Infinity'::NUMERIC
    AND valor_cop <> '-Infinity'::NUMERIC
);

-- =========================================
-- 3. COBERTURA REAL DE SERVICIOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.servicio_cubierto(
    p_servicio_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (

        SELECT 1
        FROM public.servicios se

        WHERE se.id = p_servicio_id
          AND se.cancelado = FALSE

          AND EXISTS (
              SELECT 1
              FROM public.servicio_viajeros sv
              WHERE sv.servicio_id = se.id
          )

          AND NOT EXISTS (

              SELECT 1
              FROM public.servicio_viajeros sv

              WHERE sv.servicio_id = se.id

                AND NOT EXISTS (

                    SELECT 1

                    FROM public.reserva_servicio_viajeros rv

                    JOIN public.reservas r
                      ON r.id = rv.reserva_id

                    WHERE rv.servicio_id = se.id

                      AND rv.solicitud_viajero_id =
                          sv.solicitud_viajero_id

                      AND r.cancelada = FALSE

                      AND (
                          r.tipo = 'traslado'

                          OR EXISTS (
                              SELECT 1
                              FROM public.movimientos_costos mc
                              WHERE mc.reserva_id = r.id
                                AND mc.tipo_movimiento = 'compra'
                          )
                      )

                )

          )

    );
$$;

-- =========================================
-- 4. CONFIRMACION AUTOMATICA
-- =========================================

CREATE OR REPLACE FUNCTION
private.evaluar_confirmacion(
    p_solicitud_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

BEGIN

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    IF v_solicitud.estado = 'confirmada' THEN
        RETURN TRUE;
    END IF;

    IF v_solicitud.estado <> 'en_gestion' THEN
        RETURN FALSE;
    END IF;

    -- Debe existir al menos un vuelo activo.

    IF NOT EXISTS (
        SELECT 1
        FROM public.servicios
        WHERE solicitud_id = p_solicitud_id
          AND tipo = 'vuelo'
          AND cancelado = FALSE
    ) THEN
        RETURN FALSE;
    END IF;

    -- Cada viajero debe conservar un vuelo.

    IF EXISTS (

        SELECT 1
        FROM public.solicitud_viajeros sv

        WHERE sv.solicitud_id = p_solicitud_id

          AND NOT EXISTS (

              SELECT 1

              FROM public.servicio_viajeros sev

              JOIN public.servicios se
                ON se.id = sev.servicio_id

              WHERE sev.solicitud_viajero_id = sv.id
                AND se.tipo = 'vuelo'
                AND se.cancelado = FALSE

          )

    ) THEN
        RETURN FALSE;
    END IF;

    -- Todos los servicios deben estar cubiertos.

    IF EXISTS (

        SELECT 1
        FROM public.servicios se

        WHERE se.solicitud_id = p_solicitud_id
          AND se.cancelado = FALSE
          AND NOT private.servicio_cubierto(se.id)

    ) THEN
        RETURN FALSE;
    END IF;

    UPDATE public.solicitudes
    SET
        estado = 'confirmada',
        confirmada_at = now()
    WHERE id = p_solicitud_id;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'confirmacion',
        'Todos los servicios cuentan con reservas registradas',
        'en_gestion',
        'confirmada',
        FALSE
    );

    PERFORM private.notificar(
        v_solicitud.solicitante_id,
        p_solicitud_id,
        'solicitud_confirmada',
        'Tu viaje esta confirmado',
        'Consulta el itinerario definitivo en Oval Travel.',
        'confirmacion:' ||
            p_solicitud_id::TEXT ||
            ':' ||
            v_solicitud.version::TEXT
    );

    RETURN TRUE;

END;
$$;

-- =========================================
-- 5. REGISTRO TRANSACCIONAL DE RESERVAS
-- =========================================

CREATE OR REPLACE FUNCTION
public.registrar_reserva(
    p_solicitud_id UUID,
    p_version BIGINT,
    p_clave_registro UUID,
    p_tipo public.tipo_servicio,
    p_proveedor TEXT,
    p_localizador TEXT,
    p_fecha_reserva DATE,
    p_tarifa_corporativa BOOLEAN,
    p_instrucciones TEXT,
    p_observaciones_administrativas TEXT,
    p_valor_cop NUMERIC,
    p_asignaciones JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_reserva public.reservas%ROWTYPE;

    v_asignacion JSONB;

    v_servicio_id UUID;

    v_viajero_id UUID;

    v_confirmada BOOLEAN;

BEGIN

    PERFORM private.exigir_gestor();

    IF p_clave_registro IS NULL THEN
        RAISE EXCEPTION
            'Se requiere una clave de registro';
    END IF;

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id
      AND estado IN (
          'en_gestion',
          'confirmada'
      )
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solicitud no disponible para reservas';
    END IF;

    -- Reintento de una operacion ya registrada.

    SELECT *
    INTO v_reserva
    FROM public.reservas
    WHERE solicitud_id = p_solicitud_id
      AND clave_registro = p_clave_registro;

    IF FOUND THEN

        RETURN jsonb_build_object(
            'reserva_id', v_reserva.id,
            'solicitud_id', p_solicitud_id,
            'estado', v_solicitud.estado,
            'version', v_solicitud.version,
            'registro_existente', TRUE
        );

    END IF;

    IF v_solicitud.estado <> 'en_gestion' THEN
        RAISE EXCEPTION
            'La solicitud requiere una modificacion administrativa';
    END IF;

    IF p_version IS NULL
       OR v_solicitud.version <> p_version
    THEN
        RAISE EXCEPTION
            'La solicitud fue modificada'
            USING ERRCODE = '40001';
    END IF;

    IF p_tipo IS NULL THEN
        RAISE EXCEPTION
            'Selecciona el tipo de reserva';
    END IF;

    IF jsonb_typeof(p_asignaciones)
        IS DISTINCT FROM 'array'
    THEN
        RAISE EXCEPTION
            'Formato de asignaciones invalido';
    END IF;

    IF jsonb_array_length(p_asignaciones) = 0
       OR jsonb_array_length(p_asignaciones) > 1000
    THEN
        RAISE EXCEPTION
            'Cantidad de asignaciones invalida';
    END IF;

    IF p_fecha_reserva IS NULL THEN
        RAISE EXCEPTION
            'Indica la fecha de reserva';
    END IF;

    -- Vuelos y hoteles requieren proveedor,
    -- localizador y valor registrado.

    IF p_tipo IN ('vuelo', 'hotel') THEN

        IF NULLIF(trim(p_proveedor), '') IS NULL
           OR NULLIF(trim(p_localizador), '') IS NULL
        THEN
            RAISE EXCEPTION
                'Completa el proveedor y localizador';
        END IF;

        IF p_valor_cop IS NULL
           OR p_valor_cop < 0
           OR p_valor_cop = 'NaN'::NUMERIC
           OR p_valor_cop = 'Infinity'::NUMERIC
        THEN
            RAISE EXCEPTION
                'Registra un valor valido en COP';
        END IF;

    ELSE

        IF p_valor_cop IS NOT NULL THEN
            RAISE EXCEPTION
                'Los traslados no registran costos';
        END IF;

        IF p_tarifa_corporativa IS NOT NULL THEN
            RAISE EXCEPTION
                'La tarifa corporativa no aplica al traslado';
        END IF;

        IF NULLIF(trim(p_instrucciones), '') IS NULL THEN
            RAISE EXCEPTION
                'Registra las instrucciones del traslado';
        END IF;

    END IF;

    -- Validar cada servicio y viajero.

    FOR v_asignacion IN

        SELECT value
        FROM jsonb_array_elements(p_asignaciones)

    LOOP

        v_servicio_id :=
            (v_asignacion->>'servicio_id')::UUID;

        v_viajero_id :=
            (v_asignacion->>'solicitud_viajero_id')::UUID;

        IF NOT EXISTS (

            SELECT 1

            FROM public.servicio_viajeros sv

            JOIN public.servicios se
              ON se.id = sv.servicio_id

            WHERE sv.solicitud_id = p_solicitud_id
              AND sv.servicio_id = v_servicio_id
              AND sv.solicitud_viajero_id = v_viajero_id
              AND se.tipo = p_tipo
              AND se.cancelado = FALSE

        ) THEN

            RAISE EXCEPTION
                'La asignacion no pertenece al itinerario';

        END IF;

        -- No duplicar cobertura activa.

        IF EXISTS (

            SELECT 1

            FROM public.reserva_servicio_viajeros rv

            JOIN public.reservas r
              ON r.id = rv.reserva_id

            WHERE rv.servicio_id = v_servicio_id

              AND rv.solicitud_viajero_id =
                  v_viajero_id

              AND r.cancelada = FALSE

        ) THEN

            RAISE EXCEPTION
                'El viajero ya tiene una reserva activa para este servicio';

        END IF;

        -- Exigir datos definitivos antes de reservar.

        IF EXISTS (

            SELECT 1
            FROM public.servicios se

            WHERE se.id = v_servicio_id

              AND (

                  (
                      se.tipo = 'vuelo'
                      AND (
                          NULLIF(trim(se.aerolinea), '') IS NULL
                          OR NULLIF(trim(se.numero_vuelo), '') IS NULL
                          OR NULLIF(trim(se.aeropuerto_origen), '') IS NULL
                          OR NULLIF(trim(se.aeropuerto_destino), '') IS NULL
                          OR se.fecha_inicio IS NULL
                          OR se.fecha_fin IS NULL
                          OR se.hora_inicio IS NULL
                          OR se.hora_fin IS NULL
                      )
                  )

                  OR

                  (
                      se.tipo = 'hotel'
                      AND (
                          NULLIF(trim(se.nombre_hotel), '') IS NULL
                          OR NULLIF(trim(se.direccion_hotel), '') IS NULL
                          OR se.fecha_inicio IS NULL
                          OR se.fecha_fin IS NULL
                          OR se.cantidad_habitaciones IS NULL
                      )
                  )

                  OR

                  (
                      se.tipo = 'traslado'
                      AND (
                          se.tipo_transporte IS NULL
                          OR se.fecha_inicio IS NULL
                          OR se.hora_inicio IS NULL
                          OR NULLIF(trim(se.direccion_recogida), '') IS NULL
                          OR NULLIF(trim(se.direccion_destino), '') IS NULL
                      )
                  )

              )

        ) THEN

            RAISE EXCEPTION
                'Completa los datos definitivos del servicio';

        END IF;

    END LOOP;

    -- Crear reserva.

    INSERT INTO public.reservas (
        solicitud_id,
        tipo,
        proveedor,
        localizador,
        fecha_reserva,
        tarifa_corporativa,
        instrucciones,
        observaciones_administrativas,
        registrada_por,
        clave_registro
    )
    VALUES (
        p_solicitud_id,
        p_tipo,
        NULLIF(trim(p_proveedor), ''),
        NULLIF(trim(p_localizador), ''),
        p_fecha_reserva,
        p_tarifa_corporativa,
        NULLIF(trim(p_instrucciones), ''),
        NULLIF(trim(p_observaciones_administrativas), ''),
        auth.uid(),
        p_clave_registro
    )
    RETURNING * INTO v_reserva;

    -- Vincular servicios.

    INSERT INTO public.reserva_servicios (
        solicitud_id,
        reserva_id,
        servicio_id,
        tipo
    )
    SELECT DISTINCT
        p_solicitud_id,
        v_reserva.id,
        (a.value->>'servicio_id')::UUID,
        p_tipo
    FROM jsonb_array_elements(p_asignaciones) a;

    -- Vincular viajeros individuales.

    INSERT INTO public.reserva_servicio_viajeros (
        solicitud_id,
        reserva_id,
        servicio_id,
        solicitud_viajero_id,
        asiento_asignado
    )
    SELECT
        p_solicitud_id,
        v_reserva.id,
        (a.value->>'servicio_id')::UUID,
        (a.value->>'solicitud_viajero_id')::UUID,

        CASE
            WHEN p_tipo = 'vuelo'
            THEN NULLIF(
                trim(a.value->>'asiento_asignado'),
                ''
            )
            ELSE NULL
        END

    FROM jsonb_array_elements(p_asignaciones) a;

    -- Registrar costo una sola vez.

    IF p_tipo IN ('vuelo', 'hotel') THEN

        INSERT INTO public.movimientos_costos (
            reserva_id,
            tipo_servicio,
            tipo_movimiento,
            valor_cop,
            fecha_movimiento,
            concepto,
            registrado_por
        )
        VALUES (
            v_reserva.id,
            p_tipo,
            'compra',
            p_valor_cop,
            p_fecha_reserva,
            'Registro inicial de reserva',
            auth.uid()
        );

    END IF;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'reserva_registrada',
        'Reserva registrada por administracion',
        NULL,
        NULL,
        TRUE,
        NULL,
        jsonb_build_object(
            'reserva_id', v_reserva.id,
            'tipo', p_tipo
        )
    );

    UPDATE public.solicitudes
    SET updated_at = now()
    WHERE id = p_solicitud_id;

    v_confirmada :=
        private.evaluar_confirmacion(
            p_solicitud_id
        );

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id;

    RETURN jsonb_build_object(
        'reserva_id', v_reserva.id,
        'solicitud_id', p_solicitud_id,
        'estado', v_solicitud.estado,
        'version', v_solicitud.version,
        'confirmada', v_confirmada,
        'registro_existente', FALSE
    );

END;
$$;

-- =========================================
-- 6. PROGRESO ADMINISTRATIVO
-- =========================================

CREATE OR REPLACE FUNCTION
public.progreso_solicitud(
    p_solicitud_id UUID
)
RETURNS TABLE (
    total_servicios BIGINT,
    servicios_gestionados BIGINT,
    servicios_pendientes BIGINT,
    porcentaje NUMERIC
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    IF NOT private.puede_ver_solicitud(
        p_solicitud_id
    ) THEN

        RAISE EXCEPTION
            'Solicitud no disponible'
            USING ERRCODE = '42501';

    END IF;

    RETURN QUERY

    WITH cobertura AS (

        SELECT
            private.servicio_cubierto(se.id)
                AS cubierto

        FROM public.servicios se

        WHERE se.solicitud_id = p_solicitud_id
          AND se.cancelado = FALSE

    )

    SELECT

        count(*),

        count(*) FILTER (
            WHERE cubierto
        ),

        count(*) FILTER (
            WHERE NOT cubierto
        ),

        COALESCE(
            round(
                100.0 *
                count(*) FILTER (WHERE cubierto)
                / NULLIF(count(*), 0),
                2
            ),
            0
        )

    FROM cobertura;

END;
$$;

-- =========================================
-- 7. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION
    private.servicio_cubierto(UUID),
    private.evaluar_confirmacion(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    public.registrar_reserva(
        UUID,
        BIGINT,
        UUID,
        public.tipo_servicio,
        TEXT,
        TEXT,
        DATE,
        BOOLEAN,
        TEXT,
        TEXT,
        NUMERIC,
        JSONB
    ),
    public.progreso_solicitud(UUID)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.registrar_reserva(
        UUID,
        BIGINT,
        UUID,
        public.tipo_servicio,
        TEXT,
        TEXT,
        DATE,
        BOOLEAN,
        TEXT,
        TEXT,
        NUMERIC,
        JSONB
    ),
    public.progreso_solicitud(UUID)
TO authenticated;

COMMIT;