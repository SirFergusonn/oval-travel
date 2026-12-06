BEGIN;

LOCK TABLE public.solicitudes IN ACCESS EXCLUSIVE MODE;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM public.solicitudes
        WHERE estado <> 'borrador'
           OR enviada_at IS NOT NULL
    ) THEN
        RAISE EXCEPTION
            'Existen solicitudes oficiales. Detener migración.';
    END IF;
END;
$$;

ALTER TABLE public.solicitudes
    ALTER COLUMN consecutivo DROP IDENTITY;

ALTER TABLE public.solicitudes
    ALTER COLUMN consecutivo DROP NOT NULL;

UPDATE public.solicitudes
SET consecutivo = NULL
WHERE estado = 'borrador';

CREATE SEQUENCE public.solicitudes_consecutivo_seq
    AS BIGINT
    START WITH 1
    INCREMENT BY 1
    NO CYCLE;

ALTER SEQUENCE public.solicitudes_consecutivo_seq
    OWNED BY public.solicitudes.consecutivo;

REVOKE ALL ON SEQUENCE public.solicitudes_consecutivo_seq
    FROM PUBLIC, anon, authenticated;

DO $$
DECLARE
    v_def TEXT;
    v_nueva TEXT;
BEGIN
    SELECT pg_get_functiondef(
        'public.enviar_solicitud(uuid,bigint)'::regprocedure
    )
    INTO v_def;

    v_nueva := replace(
        v_def,
        'estado = ''pendiente'',',
        'estado = ''pendiente'',
         consecutivo = nextval(
             ''public.solicitudes_consecutivo_seq''::regclass
         ),'
    );

    IF v_nueva = v_def THEN
        RAISE EXCEPTION
            'No se encontró el punto de asignación.';
    END IF;

    EXECUTE v_nueva;
END;
$$;

ALTER TABLE public.solicitudes
ADD CONSTRAINT solicitudes_consecutivo_oficial_check
CHECK (
    (
        estado = 'borrador'
        AND consecutivo IS NULL
        AND enviada_at IS NULL
    )
    OR
    (
        estado <> 'borrador'
        AND enviada_at IS NOT NULL
        AND consecutivo IS NOT NULL
        AND consecutivo > 0
    )
);

CREATE FUNCTION public.eliminar_borrador(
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
    PERFORM private.exigir_usuario_activo();

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id
      AND solicitante_id = auth.uid()
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Borrador no disponible'
            USING ERRCODE = '42501';
    END IF;

    IF v_solicitud.estado <> 'borrador'
       OR v_solicitud.enviada_at IS NOT NULL
       OR v_solicitud.consecutivo IS NOT NULL
    THEN
        RAISE EXCEPTION
            'Solo se pueden eliminar borradores no enviados';
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.reservas
        WHERE solicitud_id = p_solicitud_id
    ) OR EXISTS (
        SELECT 1 FROM public.solicitudes
        WHERE duplicada_de = p_solicitud_id
    ) OR EXISTS (
        SELECT 1 FROM private.itinerarios_solicitados
        WHERE solicitud_id = p_solicitud_id
    ) THEN
        RAISE EXCEPTION
            'El borrador tiene dependencias que impiden eliminarlo';
    END IF;

    DELETE FROM public.notificaciones
    WHERE solicitud_id = p_solicitud_id;

    DELETE FROM public.historial_solicitudes
    WHERE solicitud_id = p_solicitud_id;

    DELETE FROM public.servicio_viajeros
    WHERE solicitud_id = p_solicitud_id;

    DELETE FROM public.servicios
    WHERE solicitud_id = p_solicitud_id;

    DELETE FROM public.solicitud_viajeros
    WHERE solicitud_id = p_solicitud_id;

    DELETE FROM public.solicitudes
    WHERE id = p_solicitud_id;

    RETURN TRUE;
END;
$$;

REVOKE ALL ON FUNCTION public.eliminar_borrador(UUID)
    FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.eliminar_borrador(UUID)
    TO authenticated;

COMMIT;
