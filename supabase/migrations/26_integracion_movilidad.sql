BEGIN;

-- ==================================================
-- GUARDADO INTEGRAL CON MOVILIDAD
-- ==================================================

CREATE FUNCTION public.guardar_borrador_con_movilidad(
    p_solicitud_id UUID,
    p_version BIGINT,
    p_proyecto_id UUID,
    p_tipo_itinerario public.tipo_itinerario,
    p_comentarios TEXT,
    p_viajeros JSONB,
    p_servicios JSONB,
    p_modalidad_movilidad TEXT
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_solicitud public.solicitudes;
BEGIN

    v_solicitud :=
        public.guardar_borrador_completo(
            p_solicitud_id,
            p_version,
            p_proyecto_id,
            p_tipo_itinerario,
            p_comentarios,
            p_viajeros,
            p_servicios
        );

    UPDATE public.solicitudes
    SET modalidad_movilidad = p_modalidad_movilidad
    WHERE id = v_solicitud.id
      AND solicitante_id = auth.uid()
      AND estado = 'borrador'
    RETURNING * INTO v_solicitud;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Solicitud no disponible';
    END IF;

    RETURN v_solicitud;

END;
$$;

-- ==================================================
-- EDICION PENDIENTE CON MOVILIDAD
-- ==================================================

CREATE FUNCTION public.editar_pendiente_con_movilidad(
    p_solicitud_id UUID,
    p_version BIGINT,
    p_proyecto_id UUID,
    p_tipo_itinerario public.tipo_itinerario,
    p_comentarios TEXT,
    p_viajeros JSONB,
    p_servicios JSONB,
    p_modalidad_movilidad TEXT
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_solicitud public.solicitudes;
BEGIN

    v_solicitud :=
        public.editar_solicitud_pendiente(
            p_solicitud_id,
            p_version,
            p_proyecto_id,
            p_tipo_itinerario,
            p_comentarios,
            p_viajeros,
            p_servicios
        );

    UPDATE public.solicitudes
    SET modalidad_movilidad = p_modalidad_movilidad
    WHERE id = v_solicitud.id
      AND solicitante_id = auth.uid()
      AND estado = 'pendiente'
    RETURNING * INTO v_solicitud;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Solicitud no disponible';
    END IF;

    PERFORM private.capturar_itinerario_solicitado(
        p_solicitud_id
    );

    RETURN v_solicitud;

END;
$$;

-- ==================================================
-- PERMISOS
-- ==================================================

REVOKE ALL ON FUNCTION
public.guardar_borrador_con_movilidad(
    UUID, BIGINT, UUID, public.tipo_itinerario,
    TEXT, JSONB, JSONB, TEXT
)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.editar_pendiente_con_movilidad(
    UUID, BIGINT, UUID, public.tipo_itinerario,
    TEXT, JSONB, JSONB, TEXT
)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
public.guardar_borrador_con_movilidad(
    UUID, BIGINT, UUID, public.tipo_itinerario,
    TEXT, JSONB, JSONB, TEXT
)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.editar_pendiente_con_movilidad(
    UUID, BIGINT, UUID, public.tipo_itinerario,
    TEXT, JSONB, JSONB, TEXT
)
TO authenticated;

-- ==================================================
-- RECUPERACION EN DETALLE DE SOLICITUD
-- ==================================================

DO $$
DECLARE
    v_sql TEXT;
    v_marker TEXT := '''comentarios'',';
BEGIN

    SELECT pg_get_functiondef(
        'public.detalle_solicitud(uuid)'::regprocedure
    )
    INTO v_sql;

    IF (
        length(v_sql) -
        length(replace(v_sql, v_marker, ''))
    ) / length(v_marker) <> 1 THEN
        RAISE EXCEPTION
            'No se identifico el detalle de solicitud';
    END IF;

    v_sql := replace(
        v_sql,
        v_marker,
        '''modalidad_movilidad'', ' ||
        'v_solicitud.modalidad_movilidad, ' ||
        v_marker
    );

    EXECUTE v_sql;

END;
$$;

-- ==================================================
-- CONSERVAR MOVILIDAD AL DUPLICAR
-- ==================================================

CREATE FUNCTION private.copiar_modalidad_movilidad()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    IF NEW.duplicada_de IS NOT NULL
       AND NEW.modalidad_movilidad IS NULL
    THEN

        SELECT modalidad_movilidad
        INTO NEW.modalidad_movilidad
        FROM public.solicitudes
        WHERE id = NEW.duplicada_de
          AND solicitante_id = NEW.solicitante_id;

    END IF;

    RETURN NEW;

END;
$$;

REVOKE ALL ON FUNCTION
private.copiar_modalidad_movilidad()
FROM PUBLIC, anon, authenticated;

CREATE TRIGGER copiar_modalidad_movilidad
BEFORE INSERT ON public.solicitudes
FOR EACH ROW
EXECUTE FUNCTION private.copiar_modalidad_movilidad();

COMMIT;
