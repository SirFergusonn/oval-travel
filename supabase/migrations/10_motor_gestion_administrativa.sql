BEGIN;

-- OVAL TRAVEL
-- 10_motor_gestion_administrativa.sql

-- =========================================
-- 1. VALIDACION DEL ROL ADMINISTRATIVO
-- =========================================

CREATE OR REPLACE FUNCTION
private.exigir_gestor()
RETURNS VOID
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_usuario_activo();

    IF NOT private.es_gestor() THEN
        RAISE EXCEPTION
            'No tienes permisos de gestion'
            USING ERRCODE = '42501';
    END IF;

END;
$$;

-- =========================================
-- 2. VALIDACION DE GESTORES ELEGIBLES
-- =========================================

CREATE OR REPLACE FUNCTION
private.gestor_elegible(
    p_usuario_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = p_usuario_id
          AND p.rol IN (
              'gestor',
              'administrador'
          )
          AND private.empleado_elegible(
              p.empleado_id
          )
    );
$$;

-- =========================================
-- 3. BLOQUEO TRANSACCIONAL DE SOLICITUDES
-- =========================================

CREATE OR REPLACE FUNCTION
private.exigir_solicitud_gestionable(
    p_solicitud_id UUID,
    p_version BIGINT
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_solicitud public.solicitudes%ROWTYPE;
BEGIN

    PERFORM private.exigir_gestor();

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id
      AND estado IN (
          'pendiente',
          'en_gestion',
          'confirmada'
      )
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solicitud no disponible para gestion';
    END IF;

    IF p_version IS NULL
       OR v_solicitud.version <> p_version
    THEN
        RAISE EXCEPTION
            'La solicitud fue modificada. Actualiza la informacion'
            USING ERRCODE = '40001';
    END IF;

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 4. TOMAR UNA SOLICITUD
-- =========================================

CREATE OR REPLACE FUNCTION
public.tomar_solicitud(
    p_solicitud_id UUID,
    p_version BIGINT
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;
    v_estado_anterior public.estado_solicitud;

BEGIN

    v_solicitud :=
        private.exigir_solicitud_gestionable(
            p_solicitud_id,
            p_version
        );

    IF v_solicitud.estado = 'confirmada' THEN
        RAISE EXCEPTION
            'El viaje ya se encuentra confirmado';
    END IF;

    IF v_solicitud.gestor_id = auth.uid()
       AND v_solicitud.estado = 'en_gestion'
    THEN
        RETURN v_solicitud;
    END IF;

    IF v_solicitud.gestor_id IS NOT NULL
       AND v_solicitud.gestor_id <> auth.uid()
    THEN
        RAISE EXCEPTION
            'La solicitud ya tiene un responsable';
    END IF;

    v_estado_anterior := v_solicitud.estado;

    UPDATE public.solicitudes
    SET
        gestor_id = auth.uid(),
        estado = 'en_gestion',
        gestion_iniciada_at =
            COALESCE(
                gestion_iniciada_at,
                now()
            )
    WHERE id = p_solicitud_id
    RETURNING * INTO v_solicitud;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'inicio_gestion',
        'Gestion administrativa iniciada',
        v_estado_anterior,
        'en_gestion',
        FALSE
    );

    PERFORM private.notificar(
        v_solicitud.solicitante_id,
        p_solicitud_id,
        'solicitud_asignada',
        'Estamos gestionando tu viaje',
        'El equipo administrativo inicio la gestion de tu solicitud.',
        'inicio_gestion:' ||
            p_solicitud_id::TEXT
    );

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 5. ASIGNAR O REASIGNAR RESPONSABLE
-- =========================================

CREATE OR REPLACE FUNCTION
public.asignar_solicitud(
    p_solicitud_id UUID,
    p_version BIGINT,
    p_gestor_id UUID
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_gestor_anterior UUID;

    v_estado_anterior public.estado_solicitud;

    v_evento public.tipo_evento_solicitud;

BEGIN

    v_solicitud :=
        private.exigir_solicitud_gestionable(
            p_solicitud_id,
            p_version
        );

    IF v_solicitud.estado = 'confirmada' THEN
        RAISE EXCEPTION
            'El viaje ya se encuentra confirmado';
    END IF;

    IF NOT private.gestor_elegible(
        p_gestor_id
    ) THEN
        RAISE EXCEPTION
            'El responsable seleccionado no esta disponible';
    END IF;

    IF v_solicitud.gestor_id = p_gestor_id
       AND v_solicitud.estado = 'en_gestion'
    THEN
        RETURN v_solicitud;
    END IF;

    v_gestor_anterior :=
        v_solicitud.gestor_id;

    v_estado_anterior :=
        v_solicitud.estado;

    v_evento :=
        CASE
            WHEN v_gestor_anterior IS NULL
            THEN 'asignacion'
                ::public.tipo_evento_solicitud
            ELSE 'reasignacion'
                ::public.tipo_evento_solicitud
        END;

    UPDATE public.solicitudes
    SET
        gestor_id = p_gestor_id,
        estado = 'en_gestion',
        gestion_iniciada_at =
            COALESCE(
                gestion_iniciada_at,
                now()
            )
    WHERE id = p_solicitud_id
    RETURNING * INTO v_solicitud;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        v_evento,
        'Responsable administrativo actualizado',
        v_estado_anterior,
        'en_gestion',
        TRUE,
        jsonb_build_object(
            'gestor_id',
            v_gestor_anterior
        ),
        jsonb_build_object(
            'gestor_id',
            p_gestor_id
        )
    );

    IF v_estado_anterior = 'pendiente' THEN

        PERFORM private.registrar_evento(
            p_solicitud_id,
            'inicio_gestion',
            'Gestion administrativa iniciada',
            'pendiente',
            'en_gestion',
            FALSE
        );

        PERFORM private.notificar(
            v_solicitud.solicitante_id,
            p_solicitud_id,
            'solicitud_asignada',
            'Estamos gestionando tu viaje',
            'El equipo administrativo inicio la gestion de tu solicitud.',
            'inicio_gestion:' ||
                p_solicitud_id::TEXT
        );

    END IF;

    IF p_gestor_id <> auth.uid() THEN

        PERFORM private.notificar(
            p_gestor_id,
            p_solicitud_id,
            'solicitud_asignada',
            'Solicitud asignada',
            'Tienes una solicitud de viaje asignada.',
            'asignacion:' ||
                p_solicitud_id::TEXT ||
                ':' ||
                v_solicitud.version::TEXT
        );

    END IF;

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 6. DIRECTORIO DE GESTORES
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_gestores()
RETURNS TABLE (
    usuario_id UUID,
    nombre TEXT,
    rol public.rol_usuario
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    RETURN QUERY
    SELECT
        p.id,
        e.nombre,
        p.rol
    FROM public.profiles p
    JOIN public.empleados e
      ON e.id = p.empleado_id
    WHERE private.gestor_elegible(p.id)
    ORDER BY e.nombre, p.id;

END;
$$;

-- =========================================
-- 7. CALCULO DE PRIORIDAD
-- =========================================

CREATE OR REPLACE FUNCTION
private.calcular_prioridad(
    p_salida TIMESTAMPTZ
)
RETURNS TEXT
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
    SELECT CASE

        WHEN p_salida IS NULL
        THEN 'por_revisar'

        WHEN p_salida < now()
        THEN 'requiere_atencion'

        WHEN p_salida <=
             now() + interval '48 hours'
        THEN 'urgente'

        WHEN p_salida <=
             now() + interval '7 days'
        THEN 'alta'

        ELSE 'normal'

    END;
$$;

-- =========================================
-- 8. BANDEJA ADMINISTRATIVA
-- =========================================

CREATE OR REPLACE FUNCTION
public.bandeja_administrativa(
    p_estado public.estado_solicitud
        DEFAULT NULL,
    p_proyecto_id UUID DEFAULT NULL,
    p_gestor_id UUID DEFAULT NULL,
    p_sin_asignar BOOLEAN DEFAULT FALSE,
    p_busqueda TEXT DEFAULT '',
    p_limite INTEGER DEFAULT 50,
    p_offset INTEGER DEFAULT 0
)
RETURNS TABLE (
    solicitud_id UUID,
    consecutivo BIGINT,
    proyecto_id UUID,
    codigo_proyecto TEXT,
    nombre_proyecto TEXT,
    solicitante TEXT,
    gestor_id UUID,
    nombre_gestor TEXT,
    estado public.estado_solicitud,
    tipo_itinerario public.tipo_itinerario,
    ciudad_origen TEXT,
    ciudad_destino TEXT,
    primera_salida DATE,
    ultima_fecha DATE,
    cantidad_viajeros BIGINT,
    cantidad_servicios BIGINT,
    prioridad TEXT,
    version BIGINT,
    enviada_at TIMESTAMPTZ,
    total_resultados BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    RETURN QUERY

    WITH base AS (

        SELECT
            s.id AS solicitud_id,
            s.consecutivo,
            s.proyecto_id,
            pr.codigo AS codigo_proyecto,
            pr.nombre AS nombre_proyecto,
            es.nombre AS solicitante,
            s.gestor_id,
            eg.nombre AS nombre_gestor,
            s.estado,
            s.tipo_itinerario,
            vuelo.ciudad_origen,
            vuelo.ciudad_destino,
            fechas.primera_salida,
            fechas.ultima_fecha,
            viajeros.cantidad_viajeros,
            servicios.cantidad_servicios,

            CASE
                WHEN s.estado IN (
                    'pendiente',
                    'en_gestion'
                )
                THEN private.calcular_prioridad(
                    (
                        vuelo.fecha_inicio +
                        COALESCE(
                            vuelo.hora_inicio,
                            TIME '00:00'
                        )
                    ) AT TIME ZONE
                        COALESCE(
                            tz.name,
                            'America/Bogota'
                        )
                )
                ELSE 'no_aplica'
            END AS prioridad,

            s.version,
            s.enviada_at

        FROM public.solicitudes s

        LEFT JOIN public.proyectos pr
          ON pr.id = s.proyecto_id

        JOIN public.profiles ps
          ON ps.id = s.solicitante_id

        JOIN public.empleados es
          ON es.id = ps.empleado_id

        LEFT JOIN public.profiles pg
          ON pg.id = s.gestor_id

        LEFT JOIN public.empleados eg
          ON eg.id = pg.empleado_id

        LEFT JOIN LATERAL (

            SELECT
                se.ciudad_origen,
                se.ciudad_destino,
                se.fecha_inicio,
                se.hora_inicio,
                se.zona_horaria_inicio

            FROM public.servicios se

            WHERE se.solicitud_id = s.id
              AND se.tipo = 'vuelo'
              AND se.cancelado = FALSE

            ORDER BY
                se.fecha_inicio NULLS LAST,
                se.hora_inicio NULLS FIRST,
                se.orden,
                se.id

            LIMIT 1

        ) vuelo ON TRUE

        LEFT JOIN pg_catalog.pg_timezone_names tz
          ON tz.name =
             vuelo.zona_horaria_inicio

        LEFT JOIN LATERAL (

            SELECT

                min(se.fecha_inicio)
                    FILTER (
                        WHERE se.tipo = 'vuelo'
                    ) AS primera_salida,

                max(
                    COALESCE(
                        se.fecha_fin,
                        se.fecha_inicio
                    )
                ) AS ultima_fecha

            FROM public.servicios se

            WHERE se.solicitud_id = s.id
              AND se.cancelado = FALSE

        ) fechas ON TRUE

        LEFT JOIN LATERAL (

            SELECT count(*) AS cantidad_viajeros

            FROM public.solicitud_viajeros sv

            WHERE sv.solicitud_id = s.id

        ) viajeros ON TRUE

        LEFT JOIN LATERAL (

            SELECT count(*) AS cantidad_servicios

            FROM public.servicios se

            WHERE se.solicitud_id = s.id
              AND se.cancelado = FALSE

        ) servicios ON TRUE

        WHERE s.estado <> 'borrador'
          AND s.enviada_at IS NOT NULL

          AND (
              p_estado IS NULL
              OR s.estado = p_estado
          )

          AND (
              p_proyecto_id IS NULL
              OR s.proyecto_id = p_proyecto_id
          )

          AND (
              p_gestor_id IS NULL
              OR s.gestor_id = p_gestor_id
          )

          AND (
              NOT COALESCE(p_sin_asignar, FALSE)
              OR s.gestor_id IS NULL
          )

          AND (
              COALESCE(trim(p_busqueda), '') = ''

              OR concat_ws(
                  ' ',
                  s.consecutivo::TEXT,
                  'OV-' || lpad(
                      s.consecutivo::TEXT,
                      greatest(
                          4,
                          length(s.consecutivo::TEXT)
                      ),
                      '0'
                  ),
                  pr.codigo,
                  pr.nombre,
                  es.nombre,
                  eg.nombre,
                  vuelo.ciudad_origen,
                  vuelo.ciudad_destino
              ) ILIKE
                  '%' || trim(p_busqueda) || '%'

              OR EXISTS (
                  SELECT 1
                  FROM public.solicitud_viajeros sv
                  JOIN public.empleados ev
                    ON ev.id = sv.empleado_id
                  WHERE sv.solicitud_id = s.id
                    AND ev.nombre ILIKE
                        '%' || trim(p_busqueda) || '%'
              )
          )

    )

    SELECT
        b.*,
        count(*) OVER () AS total_resultados

    FROM base b

    ORDER BY

        CASE b.estado
            WHEN 'pendiente' THEN 1
            WHEN 'en_gestion' THEN 1
            WHEN 'confirmada' THEN 2
            WHEN 'cancelada' THEN 3
            ELSE 4
        END,

        CASE b.prioridad
            WHEN 'requiere_atencion' THEN 1
            WHEN 'urgente' THEN 2
            WHEN 'alta' THEN 3
            WHEN 'normal' THEN 4
            WHEN 'por_revisar' THEN 5
            ELSE 6
        END,

        b.primera_salida ASC NULLS LAST,
        b.enviada_at ASC NULLS LAST,
        b.solicitud_id

    LIMIT greatest(
        1,
        least(COALESCE(p_limite, 50), 200)
    )

    OFFSET greatest(
        COALESCE(p_offset, 0),
        0
    );

END;
$$;

-- =========================================
-- 9. INDICES COMPLEMENTARIOS
-- =========================================

CREATE INDEX solicitudes_bandeja_idx
ON public.solicitudes (
    estado,
    gestor_id,
    enviada_at
)
WHERE estado <> 'borrador';

CREATE INDEX servicios_vuelos_salida_idx
ON public.servicios (
    solicitud_id,
    fecha_inicio,
    hora_inicio
)
WHERE tipo = 'vuelo'
  AND cancelado = FALSE;

-- =========================================
-- 10. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION
    private.exigir_gestor(),
    private.gestor_elegible(UUID),
    private.exigir_solicitud_gestionable(
        UUID, BIGINT
    ),
    private.calcular_prioridad(TIMESTAMPTZ)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    public.tomar_solicitud(UUID, BIGINT),
    public.asignar_solicitud(
        UUID, BIGINT, UUID
    ),
    public.listar_gestores(),
    public.bandeja_administrativa(
        public.estado_solicitud,
        UUID,
        UUID,
        BOOLEAN,
        TEXT,
        INTEGER,
        INTEGER
    )
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.tomar_solicitud(UUID, BIGINT),
    public.asignar_solicitud(
        UUID, BIGINT, UUID
    ),
    public.listar_gestores(),
    public.bandeja_administrativa(
        public.estado_solicitud,
        UUID,
        UUID,
        BOOLEAN,
        TEXT,
        INTEGER,
        INTEGER
    )
TO authenticated;

COMMIT;