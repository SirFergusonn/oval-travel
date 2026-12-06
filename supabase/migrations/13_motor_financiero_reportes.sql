BEGIN;

-- OVAL TRAVEL
-- 13_motor_financiero_reportes.sql

-- =========================================
-- 1. IDEMPOTENCIA FINANCIERA
-- =========================================

ALTER TABLE public.movimientos_costos
ADD COLUMN clave_movimiento UUID;

CREATE UNIQUE INDEX movimientos_clave_unica
ON public.movimientos_costos (
    reserva_id,
    clave_movimiento
)
WHERE clave_movimiento IS NOT NULL;

CREATE INDEX movimientos_fecha_servicio_idx
ON public.movimientos_costos (
    fecha_movimiento,
    tipo_servicio
);

-- =========================================
-- 2. REGISTRO DE MOVIMIENTOS FINANCIEROS
-- =========================================

CREATE OR REPLACE FUNCTION
public.registrar_movimiento_financiero(
    p_reserva_id UUID,
    p_version BIGINT,
    p_clave_movimiento UUID,
    p_tipo public.tipo_movimiento_costo,
    p_valor_cop NUMERIC,
    p_fecha DATE,
    p_concepto TEXT,
    p_referencia_pago TEXT DEFAULT NULL,
    p_movimiento_origen_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_reserva public.reservas%ROWTYPE;

    v_solicitud public.solicitudes%ROWTYPE;

    v_movimiento public.movimientos_costos%ROWTYPE;

    v_concepto TEXT;

    v_saldo NUMERIC;

BEGIN

    PERFORM private.exigir_gestor();

    IF p_clave_movimiento IS NULL THEN
        RAISE EXCEPTION
            'Se requiere una clave de movimiento';
    END IF;

    SELECT *
    INTO v_reserva
    FROM public.reservas
    WHERE id = p_reserva_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Reserva no disponible';
    END IF;

    -- Bloquear la solicitud antes de
    -- registrar cambios financieros.

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = v_reserva.solicitud_id
      AND estado IN (
          'en_gestion',
          'confirmada',
          'cancelada'
      )
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solicitud no disponible';
    END IF;

    SELECT *
    INTO v_reserva
    FROM public.reservas
    WHERE id = p_reserva_id
    FOR UPDATE;

    -- Permitir reintentos sin duplicar
    -- movimientos financieros.

    SELECT *
    INTO v_movimiento
    FROM public.movimientos_costos
    WHERE reserva_id = p_reserva_id
      AND clave_movimiento =
          p_clave_movimiento;

    IF FOUND THEN

        IF v_movimiento.tipo_movimiento
               IS DISTINCT FROM p_tipo
           OR v_movimiento.valor_cop
               IS DISTINCT FROM p_valor_cop
           OR v_movimiento.fecha_movimiento
               IS DISTINCT FROM p_fecha
           OR v_movimiento.concepto
               IS DISTINCT FROM trim(p_concepto)
           OR v_movimiento.referencia_pago
               IS DISTINCT FROM
                   NULLIF(trim(p_referencia_pago), '')
           OR v_movimiento.movimiento_origen_id
               IS DISTINCT FROM
                   p_movimiento_origen_id
        THEN
            RAISE EXCEPTION
                'La clave ya corresponde a otro movimiento';
        END IF;

        RETURN jsonb_build_object(
            'movimiento_id', v_movimiento.id,
            'reserva_id', p_reserva_id,
            'version', v_solicitud.version,
            'registro_existente', TRUE
        );

    END IF;

    IF p_version IS NULL
       OR v_solicitud.version <> p_version
    THEN
        RAISE EXCEPTION
            'La solicitud fue modificada'
            USING ERRCODE = '40001';
    END IF;

    IF v_reserva.tipo NOT IN (
        'vuelo',
        'hotel'
    ) THEN
        RAISE EXCEPTION
            'Este servicio no admite movimientos financieros';
    END IF;

    -- La compra inicial se registra
    -- mediante registrar_reserva.

    IF p_tipo IS NULL
       OR p_tipo NOT IN (
           'devolucion',
           'penalidad',
           'ajuste'
       )
    THEN
        RAISE EXCEPTION
            'Tipo de movimiento no permitido';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.movimientos_costos
        WHERE reserva_id = p_reserva_id
          AND tipo_movimiento = 'compra'
    ) THEN
        RAISE EXCEPTION
            'La reserva no tiene una compra inicial';
    END IF;

    IF p_valor_cop IS NULL
       OR p_valor_cop = 'NaN'::NUMERIC
       OR p_valor_cop = 'Infinity'::NUMERIC
       OR p_valor_cop = '-Infinity'::NUMERIC
       OR p_valor_cop = 0
       OR abs(p_valor_cop) >= 100000000000000
       OR p_valor_cop <> round(p_valor_cop, 2)
    THEN
        RAISE EXCEPTION
            'Registra un valor valido en COP';
    END IF;

    IF p_tipo = 'devolucion'
       AND p_valor_cop >= 0
    THEN
        RAISE EXCEPTION
            'La devolucion debe tener valor negativo';
    END IF;

    IF p_tipo = 'penalidad'
       AND p_valor_cop <= 0
    THEN
        RAISE EXCEPTION
            'La penalidad debe tener valor positivo';
    END IF;

    IF p_fecha IS NULL
       OR p_fecha >
          timezone('America/Bogota', now())::DATE
    THEN
        RAISE EXCEPTION
            'Indica una fecha de movimiento valida';
    END IF;

    v_concepto :=
        private.validar_motivo(p_concepto);

    IF length(COALESCE(p_referencia_pago, ''))
       > 250
    THEN
        RAISE EXCEPTION
            'La referencia supera la longitud permitida';
    END IF;

    IF p_movimiento_origen_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM public.movimientos_costos
           WHERE id = p_movimiento_origen_id
             AND reserva_id = p_reserva_id
       )
    THEN
        RAISE EXCEPTION
            'El movimiento de origen no pertenece a la reserva';
    END IF;

    INSERT INTO public.movimientos_costos (
        reserva_id,
        tipo_servicio,
        tipo_movimiento,
        valor_cop,
        fecha_movimiento,
        concepto,
        referencia_pago,
        movimiento_origen_id,
        registrado_por,
        clave_movimiento
    )
    VALUES (
        p_reserva_id,
        v_reserva.tipo,
        p_tipo,
        p_valor_cop,
        p_fecha,
        v_concepto,
        NULLIF(trim(p_referencia_pago), ''),
        p_movimiento_origen_id,
        auth.uid(),
        p_clave_movimiento
    )
    RETURNING * INTO v_movimiento;

    PERFORM private.registrar_evento(
        v_solicitud.id,
        'movimiento_financiero',
        'Movimiento financiero registrado',
        NULL,
        NULL,
        TRUE,
        NULL,
        jsonb_build_object(
            'movimiento_id', v_movimiento.id,
            'reserva_id', p_reserva_id,
            'tipo', p_tipo,
            'valor_cop', p_valor_cop
        )
    );

    UPDATE public.solicitudes
    SET updated_at = now()
    WHERE id = v_solicitud.id
    RETURNING * INTO v_solicitud;

    SELECT COALESCE(sum(valor_cop), 0)
    INTO v_saldo
    FROM public.movimientos_costos
    WHERE reserva_id = p_reserva_id;

    RETURN jsonb_build_object(
        'movimiento_id', v_movimiento.id,
        'reserva_id', p_reserva_id,
        'costo_neto_reserva', v_saldo,
        'version', v_solicitud.version,
        'registro_existente', FALSE
    );

END;
$$;

-- =========================================
-- 3. VALIDACION DE FILTROS
-- =========================================

CREATE OR REPLACE FUNCTION
private.validar_filtros_financieros(
    p_desde DATE,
    p_hasta DATE,
    p_criterio TEXT
)
RETURNS VOID
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
BEGIN

    IF p_desde IS NULL
       OR p_hasta IS NULL
       OR p_desde > p_hasta
    THEN
        RAISE EXCEPTION
            'Selecciona un rango de fechas valido';
    END IF;

    IF NOT isfinite(p_desde)
       OR NOT isfinite(p_hasta)
    THEN
        RAISE EXCEPTION
            'Las fechas deben ser finitas';
    END IF;

    IF p_criterio IS NULL
       OR p_criterio NOT IN (
           'movimiento',
           'viaje'
       )
    THEN
        RAISE EXCEPTION
            'Criterio temporal invalido';
    END IF;

END;
$$;

-- =========================================
-- 4. BASE FINANCIERA CONSOLIDADA
-- =========================================

CREATE OR REPLACE FUNCTION
private.movimientos_filtrados(
    p_desde DATE,
    p_hasta DATE,
    p_proyecto_id UUID,
    p_tipo public.tipo_servicio,
    p_criterio TEXT
)
RETURNS TABLE (
    movimiento_id UUID,
    reserva_id UUID,
    solicitud_id UUID,
    consecutivo BIGINT,
    proyecto_id UUID,
    codigo_proyecto TEXT,
    nombre_proyecto TEXT,
    tipo_servicio public.tipo_servicio,
    tipo_movimiento public.tipo_movimiento_costo,
    proveedor TEXT,
    fecha_movimiento DATE,
    primera_fecha_viaje DATE,
    ultima_fecha_viaje DATE,
    valor_cop NUMERIC,
    concepto TEXT,
    reserva_cancelada BOOLEAN,
    estado_solicitud public.estado_solicitud
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT

        mc.id,
        r.id,
        s.id,
        s.consecutivo,
        p.id,
        p.codigo,
        p.nombre,
        mc.tipo_servicio,
        mc.tipo_movimiento,
        r.proveedor,
        mc.fecha_movimiento,
        fechas.primera_fecha,
        fechas.ultima_fecha,
        mc.valor_cop,
        mc.concepto,
        r.cancelada,
        s.estado

    FROM public.movimientos_costos mc

    JOIN public.reservas r
      ON r.id = mc.reserva_id

    JOIN public.solicitudes s
      ON s.id = r.solicitud_id

    JOIN public.proyectos p
      ON p.id = s.proyecto_id

    LEFT JOIN LATERAL (

        SELECT

            min(se.fecha_inicio)
                AS primera_fecha,

            max(
                COALESCE(
                    se.fecha_fin,
                    se.fecha_inicio
                )
            ) AS ultima_fecha

        FROM public.reserva_servicios rs

        JOIN public.servicios se
          ON se.id = rs.servicio_id

        WHERE rs.reserva_id = r.id

    ) fechas ON TRUE

    WHERE

        (
            p_proyecto_id IS NULL
            OR s.proyecto_id = p_proyecto_id
        )

        AND (
            p_tipo IS NULL
            OR mc.tipo_servicio = p_tipo
        )

        AND (

            (
                p_criterio = 'movimiento'
                AND mc.fecha_movimiento
                    BETWEEN p_desde AND p_hasta
            )

            OR

            (
                p_criterio = 'viaje'

                AND EXISTS (

                    SELECT 1

                    FROM public.reserva_servicios rs

                    JOIN public.servicios se
                      ON se.id = rs.servicio_id

                    WHERE rs.reserva_id = r.id

                      AND se.fecha_inicio <= p_hasta

                      AND COALESCE(
                          se.fecha_fin,
                          se.fecha_inicio
                      ) >= p_desde

                )

            )

        );
$$;

-- =========================================
-- 5. RESUMEN FINANCIERO POR PROYECTO
-- =========================================

CREATE OR REPLACE FUNCTION
public.resumen_costos_proyectos(
    p_desde DATE,
    p_hasta DATE,
    p_proyecto_id UUID DEFAULT NULL,
    p_tipo public.tipo_servicio DEFAULT NULL,
    p_criterio TEXT DEFAULT 'movimiento'
)
RETURNS TABLE (
    proyecto_id UUID,
    codigo_proyecto TEXT,
    nombre_proyecto TEXT,
    compras_cop NUMERIC,
    devoluciones_cop NUMERIC,
    penalidades_cop NUMERIC,
    ajustes_cop NUMERIC,
    costo_neto_cop NUMERIC,
    costo_neto_vuelos_cop NUMERIC,
    costo_neto_hoteles_cop NUMERIC,
    cantidad_reservas BIGINT,
    cantidad_solicitudes BIGINT,
    cantidad_movimientos BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    PERFORM private.validar_filtros_financieros(
        p_desde,
        p_hasta,
        p_criterio
    );

    RETURN QUERY

    SELECT

        m.proyecto_id,
        m.codigo_proyecto,
        m.nombre_proyecto,

        COALESCE(
            sum(m.valor_cop) FILTER (
                WHERE m.tipo_movimiento = 'compra'
            ),
            0
        ),

        COALESCE(
            sum(m.valor_cop) FILTER (
                WHERE m.tipo_movimiento = 'devolucion'
            ),
            0
        ),

        COALESCE(
            sum(m.valor_cop) FILTER (
                WHERE m.tipo_movimiento = 'penalidad'
            ),
            0
        ),

        COALESCE(
            sum(m.valor_cop) FILTER (
                WHERE m.tipo_movimiento = 'ajuste'
            ),
            0
        ),

        COALESCE(sum(m.valor_cop), 0),

        COALESCE(
            sum(m.valor_cop) FILTER (
                WHERE m.tipo_servicio = 'vuelo'
            ),
            0
        ),

        COALESCE(
            sum(m.valor_cop) FILTER (
                WHERE m.tipo_servicio = 'hotel'
            ),
            0
        ),

        count(DISTINCT m.reserva_id),

        count(DISTINCT m.solicitud_id),

        count(*)

    FROM private.movimientos_filtrados(
        p_desde,
        p_hasta,
        p_proyecto_id,
        p_tipo,
        p_criterio
    ) m

    GROUP BY
        m.proyecto_id,
        m.codigo_proyecto,
        m.nombre_proyecto

    ORDER BY
        sum(m.valor_cop) DESC,
        m.codigo_proyecto;

END;
$$;

-- =========================================
-- 6. DETALLE FINANCIERO PAGINADO
-- =========================================

CREATE OR REPLACE FUNCTION
public.detalle_costos(
    p_desde DATE,
    p_hasta DATE,
    p_proyecto_id UUID DEFAULT NULL,
    p_tipo public.tipo_servicio DEFAULT NULL,
    p_criterio TEXT DEFAULT 'movimiento',
    p_limite INTEGER DEFAULT 100,
    p_offset INTEGER DEFAULT 0
)
RETURNS TABLE (
    movimiento_id UUID,
    reserva_id UUID,
    solicitud_id UUID,
    consecutivo BIGINT,
    proyecto_id UUID,
    codigo_proyecto TEXT,
    nombre_proyecto TEXT,
    tipo_servicio public.tipo_servicio,
    tipo_movimiento public.tipo_movimiento_costo,
    proveedor TEXT,
    fecha_movimiento DATE,
    primera_fecha_viaje DATE,
    ultima_fecha_viaje DATE,
    valor_cop NUMERIC,
    concepto TEXT,
    reserva_cancelada BOOLEAN,
    estado_solicitud public.estado_solicitud,
    total_resultados BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    PERFORM private.validar_filtros_financieros(
        p_desde,
        p_hasta,
        p_criterio
    );

    RETURN QUERY

    SELECT

        m.*,

        count(*) OVER ()

    FROM private.movimientos_filtrados(
        p_desde,
        p_hasta,
        p_proyecto_id,
        p_tipo,
        p_criterio
    ) m

    ORDER BY
        m.fecha_movimiento DESC,
        m.movimiento_id

    LIMIT greatest(
        1,
        least(COALESCE(p_limite, 100), 1000)
    )

    OFFSET greatest(
        COALESCE(p_offset, 0),
        0
    );

END;
$$;

-- =========================================
-- 7. EVOLUCION MENSUAL DE COSTOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.evolucion_mensual_costos(
    p_desde DATE,
    p_hasta DATE,
    p_proyecto_id UUID DEFAULT NULL,
    p_tipo public.tipo_servicio DEFAULT NULL
)
RETURNS TABLE (
    mes DATE,
    compras_cop NUMERIC,
    devoluciones_cop NUMERIC,
    penalidades_cop NUMERIC,
    ajustes_cop NUMERIC,
    costo_neto_cop NUMERIC
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    PERFORM private.validar_filtros_financieros(
        p_desde,
        p_hasta,
        'movimiento'
    );

    IF p_hasta - p_desde > 3660 THEN
        RAISE EXCEPTION
            'El periodo mensual supera el limite permitido';
    END IF;

    RETURN QUERY

    WITH meses AS (

        SELECT generate_series(
            date_trunc(
                'month',
                p_desde::TIMESTAMP
            ),
            date_trunc(
                'month',
                p_hasta::TIMESTAMP
            ),
            interval '1 month'
        )::DATE AS periodo

    ),

    totales AS (

        SELECT

            date_trunc(
                'month',
                m.fecha_movimiento::TIMESTAMP
            )::DATE AS periodo,

            sum(m.valor_cop) FILTER (
                WHERE m.tipo_movimiento = 'compra'
            ) AS compras,

            sum(m.valor_cop) FILTER (
                WHERE m.tipo_movimiento = 'devolucion'
            ) AS devoluciones,

            sum(m.valor_cop) FILTER (
                WHERE m.tipo_movimiento = 'penalidad'
            ) AS penalidades,

            sum(m.valor_cop) FILTER (
                WHERE m.tipo_movimiento = 'ajuste'
            ) AS ajustes,

            sum(m.valor_cop) AS neto

        FROM private.movimientos_filtrados(
            p_desde,
            p_hasta,
            p_proyecto_id,
            p_tipo,
            'movimiento'
        ) m

        GROUP BY 1

    )

    SELECT

        me.periodo,
        COALESCE(t.compras, 0),
        COALESCE(t.devoluciones, 0),
        COALESCE(t.penalidades, 0),
        COALESCE(t.ajustes, 0),
        COALESCE(t.neto, 0)

    FROM meses me

    LEFT JOIN totales t
      ON t.periodo = me.periodo

    ORDER BY me.periodo;

END;
$$;

-- =========================================
-- 8. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION
    private.validar_filtros_financieros(
        DATE, DATE, TEXT
    ),
    private.movimientos_filtrados(
        DATE,
        DATE,
        UUID,
        public.tipo_servicio,
        TEXT
    )
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    public.registrar_movimiento_financiero(
        UUID,
        BIGINT,
        UUID,
        public.tipo_movimiento_costo,
        NUMERIC,
        DATE,
        TEXT,
        TEXT,
        UUID
    ),
    public.resumen_costos_proyectos(
        DATE,
        DATE,
        UUID,
        public.tipo_servicio,
        TEXT
    ),
    public.detalle_costos(
        DATE,
        DATE,
        UUID,
        public.tipo_servicio,
        TEXT,
        INTEGER,
        INTEGER
    ),
    public.evolucion_mensual_costos(
        DATE,
        DATE,
        UUID,
        public.tipo_servicio
    )
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.registrar_movimiento_financiero(
        UUID,
        BIGINT,
        UUID,
        public.tipo_movimiento_costo,
        NUMERIC,
        DATE,
        TEXT,
        TEXT,
        UUID
    ),
    public.resumen_costos_proyectos(
        DATE,
        DATE,
        UUID,
        public.tipo_servicio,
        TEXT
    ),
    public.detalle_costos(
        DATE,
        DATE,
        UUID,
        public.tipo_servicio,
        TEXT,
        INTEGER,
        INTEGER
    ),
    public.evolucion_mensual_costos(
        DATE,
        DATE,
        UUID,
        public.tipo_servicio
    )
TO authenticated;

COMMIT;