BEGIN;

-- OVAL TRAVEL
-- 09_motor_envio_duplicacion.sql

-- =========================================
-- 1. VALIDACION INTEGRAL DE SOLICITUDES
-- =========================================

CREATE OR REPLACE FUNCTION
private.validar_solicitud(
    p_solicitud_id UUID
)
RETURNS VOID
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
    WHERE id = p_solicitud_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solicitud no disponible';
    END IF;

    -- Proyecto activo.

    IF NOT EXISTS (
        SELECT 1
        FROM public.proyectos
        WHERE id = v_solicitud.proyecto_id
          AND activo = TRUE
    ) THEN
        RAISE EXCEPTION
            'Selecciona un proyecto activo';
    END IF;

    IF v_solicitud.tipo_itinerario IS NULL THEN
        RAISE EXCEPTION
            'Selecciona el tipo de itinerario';
    END IF;

    -- Al menos un viajero.

    IF NOT EXISTS (
        SELECT 1
        FROM public.solicitud_viajeros
        WHERE solicitud_id = p_solicitud_id
    ) THEN
        RAISE EXCEPTION
            'Selecciona al menos un viajero';
    END IF;

    -- Todos los viajeros deben ser elegibles.

    IF EXISTS (
        SELECT 1
        FROM public.solicitud_viajeros sv
        WHERE sv.solicitud_id = p_solicitud_id
          AND NOT private.empleado_elegible(
              sv.empleado_id
          )
    ) THEN
        RAISE EXCEPTION
            'Uno o varios viajeros no tienen una cuenta activa';
    END IF;

    -- Todos los viajeros deben tener vuelo.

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
        RAISE EXCEPTION
            'Todos los viajeros deben tener al menos un vuelo';
    END IF;

    -- Ningun servicio puede quedar sin viajeros.

    IF EXISTS (
        SELECT 1
        FROM public.servicios se
        WHERE se.solicitud_id = p_solicitud_id
          AND se.cancelado = FALSE
          AND NOT EXISTS (
              SELECT 1
              FROM public.servicio_viajeros sev
              WHERE sev.servicio_id = se.id
          )
    ) THEN
        RAISE EXCEPTION
            'Hay servicios sin viajeros asignados';
    END IF;

    -- Validacion de vuelos.

    IF EXISTS (
        SELECT 1
        FROM public.servicios
        WHERE solicitud_id = p_solicitud_id
          AND tipo = 'vuelo'
          AND cancelado = FALSE
          AND (
              NULLIF(trim(ciudad_origen), '') IS NULL
              OR NULLIF(trim(ciudad_destino), '') IS NULL
              OR fecha_inicio IS NULL
              OR (
                  aeropuerto_origen IS NOT NULL
                  AND aeropuerto_destino IS NOT NULL
                  AND aeropuerto_origen = aeropuerto_destino
              )
              OR (
                  aeropuerto_origen IS NULL
                  AND aeropuerto_destino IS NULL
                  AND lower(trim(ciudad_origen)) =
                      lower(trim(ciudad_destino))
                  AND pais_origen IS NOT DISTINCT FROM pais_destino
              )
          )
    ) THEN
        RAISE EXCEPTION
            'Revisa los origenes, destinos y fechas de los vuelos';
    END IF;

    -- Validacion de hospedaje.

    IF EXISTS (
        SELECT 1
        FROM public.servicios
        WHERE solicitud_id = p_solicitud_id
          AND tipo = 'hotel'
          AND cancelado = FALSE
          AND (
              NULLIF(trim(ciudad_destino), '') IS NULL
              OR fecha_inicio IS NULL
              OR fecha_fin IS NULL
              OR fecha_fin <= fecha_inicio
          )
    ) THEN
        RAISE EXCEPTION
            'Revisa las ciudades y fechas de hospedaje';
    END IF;

    -- Validacion de traslados.

    IF EXISTS (
        SELECT 1
        FROM public.servicios
        WHERE solicitud_id = p_solicitud_id
          AND tipo = 'traslado'
          AND cancelado = FALSE
          AND (
              sentido_traslado IS NULL
              OR fecha_inicio IS NULL
              OR NULLIF(trim(direccion_recogida), '') IS NULL
              OR NULLIF(trim(direccion_destino), '') IS NULL
          )
    ) THEN
        RAISE EXCEPTION
            'Completa la informacion de los traslados';
    END IF;

    -- Ida y vuelta: al menos dos trayectos
    -- por cada viajero.

    IF v_solicitud.tipo_itinerario = 'ida_vuelta'
       AND EXISTS (
           SELECT 1
           FROM public.solicitud_viajeros sv
           WHERE sv.solicitud_id = p_solicitud_id
             AND (
                 SELECT count(*)
                 FROM public.servicio_viajeros sev
                 JOIN public.servicios se
                   ON se.id = sev.servicio_id
                 WHERE sev.solicitud_viajero_id = sv.id
                   AND se.tipo = 'vuelo'
                   AND se.cancelado = FALSE
             ) < 2
       )
    THEN
        RAISE EXCEPTION
            'Cada viajero necesita vuelos de ida y regreso';
    END IF;

END;
$$;

-- =========================================
-- 2. NOTIFICACIONES INTERNAS
-- =========================================

CREATE OR REPLACE FUNCTION
private.notificar(
    p_destinatario UUID,
    p_solicitud_id UUID,
    p_tipo public.tipo_notificacion,
    p_titulo TEXT,
    p_mensaje TEXT,
    p_clave TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = p_destinatario
          AND private.empleado_elegible(
              p.empleado_id
          )
    ) THEN
        RETURN;
    END IF;

    INSERT INTO public.notificaciones (
        destinatario_id,
        solicitud_id,
        tipo,
        titulo,
        mensaje,
        clave_evento
    )
    VALUES (
        p_destinatario,
        p_solicitud_id,
        p_tipo,
        p_titulo,
        p_mensaje,
        p_clave
    )
    ON CONFLICT (
        destinatario_id,
        clave_evento
    )
    DO NOTHING;

END;
$$;

CREATE OR REPLACE FUNCTION
private.notificar_gestores(
    p_solicitud_id UUID,
    p_tipo public.tipo_notificacion,
    p_titulo TEXT,
    p_mensaje TEXT,
    p_clave TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_gestor UUID;
BEGIN

    FOR v_gestor IN
        SELECT p.id
        FROM public.profiles p
        WHERE p.rol IN (
            'gestor',
            'administrador'
        )
          AND private.empleado_elegible(
              p.empleado_id
          )
    LOOP

        PERFORM private.notificar(
            v_gestor,
            p_solicitud_id,
            p_tipo,
            p_titulo,
            p_mensaje,
            p_clave
        );

    END LOOP;

END;
$$;

-- =========================================
-- 3. ENVIO DE SOLICITUD
-- =========================================

CREATE OR REPLACE FUNCTION
public.enviar_solicitud(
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
    v_proyecto TEXT;
BEGIN

    PERFORM private.exigir_usuario_activo();

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id
      AND solicitante_id = auth.uid()
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solicitud no disponible'
            USING ERRCODE = '42501';
    END IF;

    -- Reintento de un envio ya realizado.

    IF v_solicitud.enviada_at IS NOT NULL THEN
        RETURN v_solicitud;
    END IF;

    IF v_solicitud.estado <> 'borrador' THEN
        RAISE EXCEPTION
            'La solicitud no admite envio';
    END IF;

    IF p_version IS NULL
       OR v_solicitud.version <> p_version
    THEN
        RAISE EXCEPTION
            'La solicitud fue modificada. Actualiza la informacion'
            USING ERRCODE = '40001';
    END IF;

    PERFORM private.validar_solicitud(
        p_solicitud_id
    );

    UPDATE public.solicitudes
    SET
        estado = 'pendiente',
        enviada_at = now()
    WHERE id = p_solicitud_id
    RETURNING * INTO v_solicitud;

    SELECT nombre
    INTO v_proyecto
    FROM public.proyectos
    WHERE id = v_solicitud.proyecto_id;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'envio',
        'Solicitud enviada a gestion administrativa',
        'borrador',
        'pendiente',
        FALSE
    );

    PERFORM private.notificar_gestores(
        p_solicitud_id,
        'nueva_solicitud',
        'Nueva solicitud de viaje',
        'Nueva solicitud para el proyecto '
            || v_proyecto,
        'envio:' || p_solicitud_id::TEXT
    );

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 4. EDICION DE SOLICITUDES PENDIENTES
-- =========================================

-- Se reutiliza el motor anterior, sin
-- permitir cambios parciales invalidos.

ALTER FUNCTION public.guardar_itinerario(
    UUID, BIGINT, JSONB, JSONB
)
SET SCHEMA private;

ALTER FUNCTION private.guardar_itinerario(
    UUID, BIGINT, JSONB, JSONB
)
RENAME TO guardar_itinerario_base;

REVOKE ALL ON FUNCTION
private.guardar_itinerario_base(
    UUID, BIGINT, JSONB, JSONB
)
FROM PUBLIC, anon, authenticated;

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
BEGIN

    v_solicitud :=
        private.exigir_solicitud_editable(
            p_solicitud_id,
            p_version
        );

    IF v_solicitud.estado <> 'borrador' THEN
        RAISE EXCEPTION
            'Usa la operacion de edicion integral';
    END IF;

    IF pg_column_size(p_viajeros) +
       pg_column_size(p_servicios) > 2097152
    THEN
        RAISE EXCEPTION
            'El itinerario supera el tamano permitido';
    END IF;

    RETURN private.guardar_itinerario_base(
        p_solicitud_id,
        p_version,
        p_viajeros,
        p_servicios
    );

END;
$$;

-- =========================================
-- 5. DUPLICACION DE SOLICITUDES
-- =========================================

CREATE OR REPLACE FUNCTION
public.duplicar_solicitud(
    p_solicitud_origen UUID,
    p_clave_creacion UUID
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_origen public.solicitudes%ROWTYPE;
    v_nueva public.solicitudes%ROWTYPE;

    v_servicio public.servicios%ROWTYPE;
    v_servicio_anterior UUID;

    v_empleado UUID;

BEGIN

    v_empleado :=
        private.exigir_usuario_activo();

    IF p_clave_creacion IS NULL THEN
        RAISE EXCEPTION
            'Se requiere una clave de creacion';
    END IF;

    SELECT *
    INTO v_origen
    FROM public.solicitudes
    WHERE id = p_solicitud_origen
      AND solicitante_id = auth.uid();

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solicitud no disponible para duplicar'
            USING ERRCODE = '42501';
    END IF;

    SELECT *
    INTO v_nueva
    FROM public.solicitudes
    WHERE solicitante_id = auth.uid()
      AND clave_creacion = p_clave_creacion;

    IF FOUND THEN
        RETURN v_nueva;
    END IF;

    INSERT INTO public.solicitudes (
        solicitante_id,
        proyecto_id,
        tipo_itinerario,
        comentarios,
        duplicada_de,
        clave_creacion,
        estado
    )
    VALUES (
        auth.uid(),

        CASE WHEN EXISTS (
            SELECT 1
            FROM public.proyectos
            WHERE id = v_origen.proyecto_id
              AND activo = TRUE
        )
        THEN v_origen.proyecto_id
        ELSE NULL END,

        v_origen.tipo_itinerario,
        NULL,
        v_origen.id,
        p_clave_creacion,
        'borrador'
    )
    ON CONFLICT (
        solicitante_id,
        clave_creacion
    )
    WHERE clave_creacion IS NOT NULL
    DO NOTHING
    RETURNING * INTO v_nueva;

    IF NOT FOUND THEN

        SELECT *
        INTO v_nueva
        FROM public.solicitudes
        WHERE solicitante_id = auth.uid()
          AND clave_creacion = p_clave_creacion;

        RETURN v_nueva;

    END IF;

    -- Copiar viajeros que sigan activos.

    INSERT INTO public.solicitud_viajeros (
        solicitud_id,
        empleado_id
    )
    SELECT
        v_nueva.id,
        sv.empleado_id
    FROM public.solicitud_viajeros sv
    WHERE sv.solicitud_id = v_origen.id
      AND private.empleado_elegible(
          sv.empleado_id
      );

    -- Copiar servicios vigentes con
    -- viajeros elegibles.

    FOR v_servicio IN
        SELECT se.*
        FROM public.servicios se
        WHERE se.solicitud_id = v_origen.id
          AND se.cancelado = FALSE
          AND EXISTS (
              SELECT 1
              FROM public.servicio_viajeros sev
              JOIN public.solicitud_viajeros sv
                ON sv.id = sev.solicitud_viajero_id
              WHERE sev.servicio_id = se.id
                AND private.empleado_elegible(
                    sv.empleado_id
                )
          )
        ORDER BY se.orden
    LOOP

        v_servicio_anterior := v_servicio.id;

        v_servicio.id := gen_random_uuid();
        v_servicio.solicitud_id := v_nueva.id;

        -- Las fechas deben revisarse nuevamente.

        v_servicio.fecha_inicio := NULL;
        v_servicio.fecha_fin := NULL;

        v_servicio.hora_inicio := NULL;
        v_servicio.hora_fin := NULL;

        v_servicio.numero_vuelo := NULL;

        v_servicio.observaciones := NULL;

        v_servicio.cancelado := FALSE;
        v_servicio.cancelado_at := NULL;
        v_servicio.motivo_cancelacion := NULL;

        v_servicio.created_at := now();
        v_servicio.updated_at := now();

        INSERT INTO public.servicios
        SELECT (v_servicio).*;

        INSERT INTO public.servicio_viajeros (
            solicitud_id,
            servicio_id,
            solicitud_viajero_id,
            equipaje_mochila,
            equipaje_10kg,
            equipaje_15kg,
            equipaje_23kg,
            preferencia_asiento
        )
        SELECT
            v_nueva.id,
            v_servicio.id,
            nuevo.id,
            sev.equipaje_mochila,
            sev.equipaje_10kg,
            sev.equipaje_15kg,
            sev.equipaje_23kg,
            sev.preferencia_asiento
        FROM public.servicio_viajeros sev
        JOIN public.solicitud_viajeros anterior
          ON anterior.id =
             sev.solicitud_viajero_id
        JOIN public.solicitud_viajeros nuevo
          ON nuevo.solicitud_id = v_nueva.id
         AND nuevo.empleado_id =
             anterior.empleado_id
        WHERE sev.servicio_id =
              v_servicio_anterior;

    END LOOP;

    PERFORM private.registrar_evento(
        v_nueva.id,
        'duplicacion',
        'Borrador creado a partir de un viaje anterior',
        NULL,
        'borrador',
        FALSE
    );

    RETURN v_nueva;

END;
$$;

-- =========================================
-- 6. CANCELACION POR EL SOLICITANTE
-- =========================================

CREATE OR REPLACE FUNCTION
public.cancelar_mi_solicitud(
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
BEGIN

    v_solicitud :=
        private.exigir_solicitud_editable(
            p_solicitud_id,
            p_version
        );

    IF NULLIF(trim(p_motivo), '') IS NULL
       OR length(p_motivo) > 2000
    THEN
        RAISE EXCEPTION
            'Indica un motivo de cancelacion valido';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.reservas
        WHERE solicitud_id = p_solicitud_id
    ) THEN
        RAISE EXCEPTION
            'La cancelacion requiere gestion administrativa';
    END IF;

    v_estado_anterior := v_solicitud.estado;

    UPDATE public.servicios
    SET
        cancelado = TRUE,
        cancelado_at = now(),
        motivo_cancelacion = trim(p_motivo)
    WHERE solicitud_id = p_solicitud_id
      AND cancelado = FALSE;

    UPDATE public.solicitudes
    SET
        estado = 'cancelada',
        cancelada_at = now(),
        motivo_cancelacion = trim(p_motivo)
    WHERE id = p_solicitud_id
    RETURNING * INTO v_solicitud;

    PERFORM private.registrar_evento(
        p_solicitud_id,
        'cancelacion',
        'Solicitud cancelada por el solicitante',
        v_estado_anterior,
        'cancelada',
        FALSE
    );

    IF v_estado_anterior = 'pendiente' THEN

        PERFORM private.notificar_gestores(
            p_solicitud_id,
            'solicitud_cancelada',
            'Solicitud cancelada',
            'El solicitante cancelo una solicitud pendiente.',
            'cancelacion:' || p_solicitud_id::TEXT
        );

    END IF;

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 7. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION
    private.validar_solicitud(UUID),
    private.notificar(
        UUID, UUID,
        public.tipo_notificacion,
        TEXT, TEXT, TEXT
    ),
    private.notificar_gestores(
        UUID,
        public.tipo_notificacion,
        TEXT, TEXT, TEXT
    )
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    public.enviar_solicitud(UUID, BIGINT),
    public.guardar_itinerario(
        UUID, BIGINT, JSONB, JSONB
    ),
    public.duplicar_solicitud(UUID, UUID),
    public.cancelar_mi_solicitud(
        UUID, BIGINT, TEXT
    )
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.enviar_solicitud(UUID, BIGINT),
    public.guardar_itinerario(
        UUID, BIGINT, JSONB, JSONB
    ),
    public.duplicar_solicitud(UUID, UUID),
    public.cancelar_mi_solicitud(
        UUID, BIGINT, TEXT
    )
TO authenticated;

COMMIT;