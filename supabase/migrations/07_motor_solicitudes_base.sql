BEGIN;

-- OVAL TRAVEL
-- 07_motor_solicitudes_base.sql

-- =========================================
-- 1. AJUSTES COMPLEMENTARIOS DEL MODELO
-- =========================================

ALTER TABLE public.empleados
ADD COLUMN equipaje_mochila BOOLEAN
    NOT NULL DEFAULT FALSE,
ADD COLUMN equipaje_10kg BOOLEAN
    NOT NULL DEFAULT FALSE,
ADD COLUMN equipaje_15kg BOOLEAN
    NOT NULL DEFAULT FALSE,
ADD COLUMN equipaje_23kg BOOLEAN
    NOT NULL DEFAULT FALSE;

ALTER TABLE public.documentos_viaje
ALTER COLUMN fecha_vencimiento DROP NOT NULL;

ALTER TABLE public.solicitudes
ADD COLUMN clave_creacion UUID,
ADD COLUMN version BIGINT NOT NULL DEFAULT 1;

ALTER TABLE public.solicitudes
ADD CONSTRAINT solicitudes_version_positiva
CHECK (version > 0);

CREATE UNIQUE INDEX solicitudes_creacion_unica
ON public.solicitudes (
    solicitante_id,
    clave_creacion
)
WHERE clave_creacion IS NOT NULL;

-- =========================================
-- 2. CONTROL DE VERSIONES
-- =========================================

CREATE OR REPLACE FUNCTION
private.incrementar_version_solicitud()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.version := OLD.version + 1;
    RETURN NEW;
END;
$$;

CREATE TRIGGER solicitudes_incrementar_version
BEFORE UPDATE ON public.solicitudes
FOR EACH ROW
EXECUTE FUNCTION
private.incrementar_version_solicitud();

-- =========================================
-- 3. VALIDACION DE SESION
-- =========================================

CREATE OR REPLACE FUNCTION
private.exigir_usuario_activo()
RETURNS UUID
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_empleado UUID;
BEGIN

    v_empleado := private.empleado_actual();

    IF v_empleado IS NULL THEN
        RAISE EXCEPTION
            'Tu cuenta no tiene acceso activo'
            USING ERRCODE = '42501';
    END IF;

    RETURN v_empleado;

END;
$$;

-- =========================================
-- 4. VALIDACION DE EDICION
-- =========================================

CREATE OR REPLACE FUNCTION
private.exigir_solicitud_editable(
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

    PERFORM private.exigir_usuario_activo();

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solicitud no disponible'
            USING ERRCODE = '42501';
    END IF;

    IF v_solicitud.solicitante_id
        IS DISTINCT FROM auth.uid()
    THEN
        RAISE EXCEPTION
            'Solicitud no disponible'
            USING ERRCODE = '42501';
    END IF;

    IF v_solicitud.estado NOT IN (
        'borrador',
        'pendiente'
    ) THEN
        RAISE EXCEPTION
            'La solicitud ya no admite edicion directa';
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
-- 5. REGISTRO INTERNO DE HISTORIAL
-- =========================================

CREATE OR REPLACE FUNCTION
private.registrar_evento(
    p_solicitud_id UUID,
    p_evento public.tipo_evento_solicitud,
    p_descripcion TEXT,
    p_estado_anterior public.estado_solicitud
        DEFAULT NULL,
    p_estado_nuevo public.estado_solicitud
        DEFAULT NULL,
    p_solo_administrativo BOOLEAN
        DEFAULT TRUE,
    p_datos_anteriores JSONB
        DEFAULT NULL,
    p_datos_nuevos JSONB
        DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    INSERT INTO public.historial_solicitudes (
        solicitud_id,
        actor_id,
        evento,
        descripcion,
        estado_anterior,
        estado_nuevo,
        solo_administrativo,
        datos_anteriores,
        datos_nuevos
    )
    VALUES (
        p_solicitud_id,
        auth.uid(),
        p_evento,
        p_descripcion,
        p_estado_anterior,
        p_estado_nuevo,
        p_solo_administrativo,
        p_datos_anteriores,
        p_datos_nuevos
    );

END;
$$;

-- =========================================
-- 6. CREACION DE BORRADORES
-- =========================================

CREATE OR REPLACE FUNCTION
public.crear_borrador(
    p_clave_creacion UUID,
    p_proyecto_id UUID DEFAULT NULL,
    p_tipo_itinerario public.tipo_itinerario
        DEFAULT NULL
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_empleado UUID;
    v_solicitud public.solicitudes%ROWTYPE;
BEGIN

    v_empleado :=
        private.exigir_usuario_activo();

    IF p_clave_creacion IS NULL THEN
        RAISE EXCEPTION
            'Se requiere una clave de creacion';
    END IF;

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE solicitante_id = auth.uid()
      AND clave_creacion = p_clave_creacion;

    IF FOUND THEN
        RETURN v_solicitud;
    END IF;

    IF p_proyecto_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM public.proyectos
           WHERE id = p_proyecto_id
             AND activo = TRUE
       )
    THEN
        RAISE EXCEPTION
            'El proyecto no esta disponible';
    END IF;

    INSERT INTO public.solicitudes (
        solicitante_id,
        proyecto_id,
        tipo_itinerario,
        estado,
        clave_creacion
    )
    VALUES (
        auth.uid(),
        p_proyecto_id,
        p_tipo_itinerario,
        'borrador',
        p_clave_creacion
    )
    ON CONFLICT (
        solicitante_id,
        clave_creacion
    )
    WHERE clave_creacion IS NOT NULL
    DO NOTHING
    RETURNING * INTO v_solicitud;

    IF NOT FOUND THEN

        SELECT *
        INTO v_solicitud
        FROM public.solicitudes
        WHERE solicitante_id = auth.uid()
          AND clave_creacion = p_clave_creacion;

        RETURN v_solicitud;

    END IF;

    INSERT INTO public.solicitud_viajeros (
        solicitud_id,
        empleado_id
    )
    VALUES (
        v_solicitud.id,
        v_empleado
    );

    PERFORM private.registrar_evento(
        v_solicitud.id,
        'creacion',
        'Borrador creado',
        NULL,
        'borrador',
        FALSE
    );

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 7. GUARDADO DE INFORMACION GENERAL
-- =========================================

CREATE OR REPLACE FUNCTION
public.guardar_datos_borrador(
    p_solicitud_id UUID,
    p_version BIGINT,
    p_proyecto_id UUID,
    p_tipo_itinerario public.tipo_itinerario,
    p_comentarios TEXT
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
            'Esta operacion requiere un borrador';
    END IF;

    IF p_proyecto_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM public.proyectos
           WHERE id = p_proyecto_id
             AND activo = TRUE
       )
    THEN
        RAISE EXCEPTION
            'El proyecto no esta disponible';
    END IF;

    IF length(COALESCE(p_comentarios, ''))
        > 5000
    THEN
        RAISE EXCEPTION
            'Los comentarios superan el limite permitido';
    END IF;

    UPDATE public.solicitudes
    SET
        proyecto_id = p_proyecto_id,
        tipo_itinerario = p_tipo_itinerario,
        comentarios =
            NULLIF(trim(p_comentarios), '')
    WHERE id = p_solicitud_id
    RETURNING * INTO v_solicitud;

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 8. PREFERENCIAS PERSONALES
-- =========================================

CREATE OR REPLACE FUNCTION
public.actualizar_mis_preferencias(
    p_celular TEXT,
    p_programa_1 TEXT,
    p_numero_1 TEXT,
    p_programa_2 TEXT,
    p_numero_2 TEXT,
    p_asiento TEXT,
    p_aerolinea TEXT,
    p_hotel TEXT,
    p_preferencias TEXT,
    p_mochila BOOLEAN,
    p_equipaje_10kg BOOLEAN,
    p_equipaje_15kg BOOLEAN,
    p_equipaje_23kg BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_empleado UUID;
BEGIN

    v_empleado :=
        private.exigir_usuario_activo();

    IF p_asiento IS NOT NULL
       AND p_asiento NOT IN (
           'ventana',
           'pasillo',
           'indiferente'
       )
    THEN
        RAISE EXCEPTION
            'Preferencia de asiento invalida';
    END IF;

    IF (
        NULLIF(trim(p_programa_1), '') IS NULL
    ) <> (
        NULLIF(trim(p_numero_1), '') IS NULL
    ) THEN
        RAISE EXCEPTION
            'Completa el primer programa de viajero frecuente';
    END IF;

    IF (
        NULLIF(trim(p_programa_2), '') IS NULL
    ) <> (
        NULLIF(trim(p_numero_2), '') IS NULL
    ) THEN
        RAISE EXCEPTION
            'Completa el segundo programa de viajero frecuente';
    END IF;

    IF length(COALESCE(p_celular, '')) > 40
       OR length(COALESCE(p_programa_1, '')) > 150
       OR length(COALESCE(p_numero_1, '')) > 100
       OR length(COALESCE(p_programa_2, '')) > 150
       OR length(COALESCE(p_numero_2, '')) > 100
       OR length(COALESCE(p_aerolinea, '')) > 150
       OR length(COALESCE(p_hotel, '')) > 250
       OR length(COALESCE(p_preferencias, '')) > 2000
    THEN
        RAISE EXCEPTION
            'Uno o varios campos superan la longitud permitida';
    END IF;

    UPDATE public.empleados
    SET
        celular =
            NULLIF(trim(p_celular), ''),
        programa_frecuente_1 =
            NULLIF(trim(p_programa_1), ''),
        numero_frecuente_1 =
            NULLIF(trim(p_numero_1), ''),
        programa_frecuente_2 =
            NULLIF(trim(p_programa_2), ''),
        numero_frecuente_2 =
            NULLIF(trim(p_numero_2), ''),
        preferencia_asiento = p_asiento,
        aerolinea_preferida =
            NULLIF(trim(p_aerolinea), ''),
        hotel_preferido =
            NULLIF(trim(p_hotel), ''),
        preferencias_adicionales =
            NULLIF(trim(p_preferencias), ''),
        equipaje_mochila =
            COALESCE(p_mochila, FALSE),
        equipaje_10kg =
            COALESCE(p_equipaje_10kg, FALSE),
        equipaje_15kg =
            COALESCE(p_equipaje_15kg, FALSE),
        equipaje_23kg =
            COALESCE(p_equipaje_23kg, FALSE)
    WHERE id = v_empleado;

END;
$$;

-- =========================================
-- 9. NOTIFICACIONES LEIDAS
-- =========================================

CREATE OR REPLACE FUNCTION
public.marcar_notificacion_leida(
    p_notificacion_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_usuario_activo();

    UPDATE public.notificaciones
    SET leida_at = COALESCE(leida_at, now())
    WHERE id = p_notificacion_id
      AND destinatario_id = auth.uid();

END;
$$;

CREATE OR REPLACE FUNCTION
public.marcar_todas_notificaciones_leidas()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_total INTEGER;
BEGIN

    PERFORM private.exigir_usuario_activo();

    UPDATE public.notificaciones
    SET leida_at = now()
    WHERE destinatario_id = auth.uid()
      AND leida_at IS NULL;

    GET DIAGNOSTICS v_total = ROW_COUNT;

    RETURN v_total;

END;
$$;

-- =========================================
-- 10. PERMISOS DE FUNCIONES INTERNAS
-- =========================================

REVOKE ALL ON FUNCTION
    private.incrementar_version_solicitud(),
    private.exigir_usuario_activo(),
    private.exigir_solicitud_editable(UUID, BIGINT),
    private.registrar_evento(
        UUID,
        public.tipo_evento_solicitud,
        TEXT,
        public.estado_solicitud,
        public.estado_solicitud,
        BOOLEAN,
        JSONB,
        JSONB
    )
FROM PUBLIC, anon, authenticated;

-- =========================================
-- 11. PERMISOS DE FUNCIONES PUBLICAS
-- =========================================

REVOKE ALL ON FUNCTION
    public.crear_borrador(
        UUID,
        UUID,
        public.tipo_itinerario
    ),
    public.guardar_datos_borrador(
        UUID,
        BIGINT,
        UUID,
        public.tipo_itinerario,
        TEXT
    ),
    public.actualizar_mis_preferencias(
        TEXT, TEXT, TEXT, TEXT, TEXT,
        TEXT, TEXT, TEXT, TEXT,
        BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN
    ),
    public.marcar_notificacion_leida(UUID),
    public.marcar_todas_notificaciones_leidas()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.crear_borrador(
        UUID,
        UUID,
        public.tipo_itinerario
    ),
    public.guardar_datos_borrador(
        UUID,
        BIGINT,
        UUID,
        public.tipo_itinerario,
        TEXT
    ),
    public.actualizar_mis_preferencias(
        TEXT, TEXT, TEXT, TEXT, TEXT,
        TEXT, TEXT, TEXT, TEXT,
        BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN
    ),
    public.marcar_notificacion_leida(UUID),
    public.marcar_todas_notificaciones_leidas()
TO authenticated;

COMMIT;